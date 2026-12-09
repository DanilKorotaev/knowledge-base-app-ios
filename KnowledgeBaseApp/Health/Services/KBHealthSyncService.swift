import Foundation

enum KBHealthSyncServiceError: Error, Equatable {
    case healthDataUnavailable
    case apiUnavailable
    case invalidDateRange
}

/// Orchestrates HealthKit export and upload via KB App API (no client-side WebDAV).
final class KBHealthSyncService {
    typealias ProgressHandler
        = (_ stage: String, _ uploadedCount: Int, _ totalCount: Int?) -> Void

    private let healthKit: HealthKitServiceProtocol
    private let apiClient: HealthAPIClientProtocol
    private let clock: () -> Date
    private let jsonEncoder: () -> JSONEncoder
    private let calendar: Calendar
    private let uploadBatchSize: Int

    private static let syncStatePath = "sync_state.json"
    private static let workoutBatchLimit = 50

    static let defaultDailyBackfillMaxAgeDays = 1_095
    /// Missed calendar days filled by `syncRecent` (BG-safe; longer gaps use history sync).
    static let recentDailyCatchUpMaxDays = 45

    var onProgress: ProgressHandler?

    init(
        healthKit: HealthKitServiceProtocol = HealthKitService(),
        apiClient: HealthAPIClientProtocol,
        clock: @escaping () -> Date = Date.init,
        jsonEncoder: @escaping () -> JSONEncoder = {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            return encoder
        },
        calendar: Calendar = .current,
        uploadBatchSize: Int = 10
    ) {
        self.healthKit = healthKit
        self.apiClient = apiClient
        self.clock = clock
        self.jsonEncoder = jsonEncoder
        self.calendar = calendar
        self.uploadBatchSize = uploadBatchSize
    }

    /// Incremental workouts + daily catch-up since last export (capped) through today.
    func syncRecent() async throws {
        guard healthKit.isHealthDataAvailable else {
            throw KBHealthSyncServiceError.healthDataUnavailable
        }

        let now = clock()
        let encoder = jsonEncoder()
        let remoteState = try await apiClient.fetchSyncState()

        var pendingUploads: [(Data, String)] = []

        onProgress?("workouts", 0, nil)
        var anchorData = remoteState?.workoutQueryAnchor
            .flatMap { Data(base64Encoded: $0) }
        var workoutAnchorBase64 = remoteState?.workoutQueryAnchor

        while true {
            let (batch, newAnchorData) = try await healthKit
                .fetchWorkoutsIncremental(
                anchor: anchorData,
                limit: Self.workoutBatchLimit
            )
            if let newAnchorData {
                workoutAnchorBase64 = newAnchorData.base64EncodedString()
            }
            if batch.isEmpty { break }
            for input in batch {
                let workout = healthKit.makeWorkoutData(from: input)
                let fileData = try encoder.encode(workout)
                pendingUploads
                    .append(
                        (
                            fileData,
                            "workouts/\(input.date)_"
                                + "\(input.sourceIdentifier).json"
                        )
                    )
            }
            onProgress?("workouts", pendingUploads.count, nil)
            anchorData = newAnchorData
        }

        onProgress?("daily", pendingUploads.count, nil)
        let dailyDays = Self.recentDailyDaysToExport(
            lastDailyExportDate: remoteState?.lastDailyExportDate,
            now: now,
            calendar: calendar,
            maxCatchUpDays: Self.recentDailyCatchUpMaxDays
        )
        var latestDailyKey: String?
        for day in dailyDays {
            let dailyInput = try await healthKit.dailyAggregationInput(for: day)
            let daily = healthKit.makeDailyHealthData(from: dailyInput)
            pendingUploads.append(
                (try encoder.encode(daily), "daily/\(dailyInput.date).json")
            )
            latestDailyKey = dailyInput.date
            onProgress?("daily", pendingUploads.count, nil)
        }

        let state = SyncState(
            lastSyncedAt: CalendarDayFormatter.iso8601UTCSeconds(from: now),
            lastDailyExportDate: latestDailyKey
                ?? remoteState?.lastDailyExportDate,
            workoutQueryAnchor: workoutAnchorBase64,
            dailyBackfillOldestCompleted: remoteState?
                .dailyBackfillOldestCompleted,
            notes: remoteState?.notes
        )
        pendingUploads.append((try encoder.encode(state), Self.syncStatePath))

        try await uploadAll(pendingUploads)
        SyncRunStore.recordSuccess(at: clock())
        onProgress?("done", pendingUploads.count, pendingUploads.count)
    }

    /// Days from the day after `lastDailyExportDate` through today (inclusive), capped.
    static func recentDailyDaysToExport(
        lastDailyExportDate: String?,
        now: Date,
        calendar: Calendar,
        maxCatchUpDays: Int = recentDailyCatchUpMaxDays
    ) -> [Date] {
        let today = calendar.startOfDay(for: now)
        guard maxCatchUpDays > 0 else { return [today] }

        guard let lastKey = lastDailyExportDate,
              let lastDay = CalendarDayFormatter.startOfDay(
                  fromYyyyMMdd: lastKey,
                  calendar: calendar
              ) else {
            return [today]
        }

        guard var cursor = calendar.date(
            byAdding: .day,
            value: 1,
            to: lastDay
        ) else {
            return [today]
        }

        var days: [Date] = []
        while cursor <= today {
            days.append(cursor)
            guard let next = calendar.date(
                byAdding: .day,
                value: 1,
                to: cursor
            ) else { break }
            cursor = next
        }

        if days.isEmpty {
            // Same calendar day as last export — still refresh today.
            return [today]
        }
        if days.count > maxCatchUpDays {
            return Array(days.suffix(maxCatchUpDays))
        }
        return days
    }

    /// Upload daily JSON files for each calendar day in the inclusive range.
    /// Exports and uploads in batches so multi-year backfills do not retain every day in memory.
    /// Set `ignoreBackfillCheckpoint` to re-export days that were uploaded in a prior run.
    func syncDailyHistory(
        from startDate: Date,
        to endDate: Date,
        ignoreBackfillCheckpoint: Bool = false
    ) async throws {
        guard healthKit.isHealthDataAvailable else {
            throw KBHealthSyncServiceError.healthDataUnavailable
        }

        let range = normalizedDayRange(from: startDate, to: endDate)
        guard range.start <= range.end else {
            throw KBHealthSyncServiceError.invalidDateRange
        }

        let now = clock()
        let encoder = jsonEncoder()
        let remoteState = try await apiClient.fetchSyncState()

        var progress = DailyHistoryProgress(
            mergedOldest: remoteState?.dailyBackfillOldestCompleted,
            latestDaily: remoteState?.lastDailyExportDate
        )

        var cursor = range.end
        if !ignoreBackfillCheckpoint,
           let oldestKey = remoteState?.dailyBackfillOldestCompleted,
           let oldestDay = CalendarDayFormatter
               .startOfDay(fromYyyyMMdd: oldestKey, calendar: calendar),
           oldestDay >= range.start,
           let resumeCursor = calendar
               .date(byAdding: .day, value: -1, to: oldestDay) {
            cursor = min(cursor, resumeCursor)
        }

        progress.totalDays = inclusiveDayCount(from: range.start, to: cursor)
        progress.uploadTotal = max(progress.totalDays, 1)
        let resumeKey = CalendarDayFormatter.yyyyMMdd(for: cursor)
        HealthSyncLogger.historyStarted(
            from: CalendarDayFormatter.yyyyMMdd(for: range.start),
            to: CalendarDayFormatter.yyyyMMdd(for: range.end),
            resumeFrom: resumeKey,
            totalDays: progress.totalDays
        )

        onProgress?("history", 0, progress.totalDays)
        while cursor >= range.start {
            try await appendHistoryDay(
                cursor: cursor,
                encoder: encoder,
                progress: &progress,
                remoteState: remoteState
            )
            guard let previous = calendar
                .date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }

        try await flushDailyBatchIfNeeded(
            progress: &progress,
            encoder: encoder,
            remoteState: remoteState,
            force: true
        )

        try await uploadHistorySyncState(
            now: now,
            encoder: encoder,
            remoteState: remoteState,
            progress: progress
        )
    }
}

extension KBHealthSyncService {
    private func uploadHistorySyncState(
        now: Date,
        encoder: JSONEncoder,
        remoteState: SyncState?,
        progress: DailyHistoryProgress
    ) async throws {
        let state = SyncState(
            lastSyncedAt: CalendarDayFormatter.iso8601UTCSeconds(from: now),
            lastDailyExportDate: progress.latestDaily,
            workoutQueryAnchor: remoteState?.workoutQueryAnchor,
            dailyBackfillOldestCompleted: progress.mergedOldest,
            notes: remoteState?.notes
        )
        let stateData = try encoder.encode(state)
        onProgress?(
            "uploading",
            progress.uploadedDailyFiles + 1,
            progress.uploadTotal
        )
        _ = try await apiClient.uploadSyncFiles([
            HealthSyncFileUpload(path: Self.syncStatePath, data: stateData)
        ])
        SyncRunStore.recordSuccess(at: clock())
        onProgress?("done", progress.uploadTotal, progress.uploadTotal)
        HealthSyncLogger.historyFinished(
            uploaded: progress.uploadedDailyFiles,
            total: progress.uploadTotal,
            oldest: progress.mergedOldest
        )
    }

    private struct DailyHistoryProgress {
        var pendingBatch: [(Data, String)] = []
        var mergedOldest: String?
        var latestDaily: String?
        var processedDays = 0
        var uploadedDailyFiles = 0
        var totalDays = 0
        var uploadTotal = 1
    }

    private func appendHistoryDay(
        cursor: Date,
        encoder: JSONEncoder,
        progress: inout DailyHistoryProgress,
        remoteState: SyncState?
    ) async throws {
        let dayKey = CalendarDayFormatter.yyyyMMdd(for: cursor)
        let input: DailyAggregationInput
        do {
            input = try await healthKit.dailyAggregationInput(for: cursor)
        } catch {
            HealthSyncLogger.historyFailed("day \(dayKey): "
                + "\(error.localizedDescription)")
            throw error
        }
        let daily = healthKit.makeDailyHealthData(from: input)
        progress.pendingBatch
            .append((try encoder.encode(daily), "daily/\(input.date).json"))
        progress.mergedOldest
            = [progress.mergedOldest, input.date].compactMap { $0 }.min()
        if progress.latestDaily == nil || input
            .date > (progress.latestDaily ?? "") {
            progress.latestDaily = input.date
        }
        progress.processedDays += 1
        onProgress?(
            "history",
            progress.processedDays,
            progress.totalDays
        )
        try await flushDailyBatchIfNeeded(
            progress: &progress,
            encoder: encoder,
            remoteState: remoteState
        )
    }

    func loadTodayPreview() async throws -> DailyHealthData {
        guard healthKit.isHealthDataAvailable else {
            throw KBHealthSyncServiceError.healthDataUnavailable
        }
        let input = try await healthKit.dailyAggregationInput(for: clock())
        return healthKit.makeDailyHealthData(from: input)
    }

    private func uploadAll(_ pendingUploads: [(Data, String)]) async throws {
        let total = pendingUploads.count
        guard total > 0 else { return }
        var uploaded = 0
        var index = pendingUploads.startIndex
        while index < pendingUploads.endIndex {
            let end = pendingUploads
                .index(
                    index,
                    offsetBy: uploadBatchSize,
                    limitedBy: pendingUploads.endIndex
                )
                ?? pendingUploads.endIndex
            let batch = Array(pendingUploads[index ..< end])
            let files = batch
                .map { HealthSyncFileUpload(path: $0.1, data: $0.0) }
            uploaded += batch.count
            onProgress?("uploading", uploaded, total)
            _ = try await apiClient.uploadSyncFiles(files)
            index = end
        }
    }

    private func normalizedDayRange(from start: Date, to end: Date)
        -> (start: Date, end: Date) {
        let todayStart = calendar.startOfDay(for: clock())
        let rawStart = calendar.startOfDay(for: min(start, end))
        let rawEnd = calendar.startOfDay(for: max(start, end))
        let cappedEnd = min(rawEnd, todayStart)
        return (rawStart, cappedEnd)
    }

    private func inclusiveDayCount(from start: Date, to end: Date) -> Int {
        let startDay = calendar.startOfDay(for: start)
        let endDay = calendar.startOfDay(for: end)
        let dayDelta = calendar
            .dateComponents([.day], from: startDay, to: endDay).day ?? 0
        return max(0, dayDelta) + 1
    }

    private func flushDailyBatchIfNeeded(
        progress: inout DailyHistoryProgress,
        encoder: JSONEncoder,
        remoteState: SyncState?,
        force: Bool = false
    ) async throws {
        let pendingCount = progress.pendingBatch.count
        guard force || pendingCount >= uploadBatchSize else { return }
        guard pendingCount > 0 else { return }
        progress.uploadedDailyFiles += pendingCount
        onProgress?(
            "uploading",
            progress.uploadedDailyFiles,
            progress.uploadTotal
        )
        let files = progress.pendingBatch
            .map { HealthSyncFileUpload(path: $0.1, data: $0.0) }
        _ = try await apiClient.uploadSyncFiles(files)
        progress.pendingBatch.removeAll(keepingCapacity: true)

        let checkpoint = SyncState(
            lastSyncedAt: CalendarDayFormatter.iso8601UTCSeconds(from: clock()),
            lastDailyExportDate: progress.latestDaily,
            workoutQueryAnchor: remoteState?.workoutQueryAnchor,
            dailyBackfillOldestCompleted: progress.mergedOldest,
            notes: remoteState?.notes
        )
        let stateData = try encoder.encode(checkpoint)
        _ = try await apiClient.uploadSyncFiles([
            HealthSyncFileUpload(path: Self.syncStatePath, data: stateData)
        ])
        HealthSyncLogger.batchUploaded(
            days: pendingCount,
            uploaded: progress.uploadedDailyFiles,
            total: progress.uploadTotal,
            oldest: progress.mergedOldest
        )
    }
}
