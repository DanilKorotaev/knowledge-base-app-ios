import Foundation
import HealthKit
@testable import KnowledgeBaseApp
import Testing

@Suite("KBHealthSync catch-up")
struct KBHealthSyncCatchUpTests {
    @Test("recentDailyDaysToExport fills gap after last daily through today")
    func recentDailyDaysCatchUp() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone.gmt
        let now = try #require(
            ISO8601DateFormatter().date(from: "2026-03-01T12:00:00Z")
        )
        let days = KBHealthSyncService.recentDailyDaysToExport(
            lastDailyExportDate: "2026-02-27",
            now: now,
            calendar: cal,
            maxCatchUpDays: 45
        )
        let keys = days.map { CalendarDayFormatter.yyyyMMdd(for: $0) }
        #expect(keys == ["2026-02-28", "2026-03-01"])
    }

    @Test("recentDailyDaysToExport caps long gaps")
    func recentDailyDaysCap() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone.gmt
        let now = try #require(
            ISO8601DateFormatter().date(from: "2026-03-01T12:00:00Z")
        )
        let days = KBHealthSyncService.recentDailyDaysToExport(
            lastDailyExportDate: "2025-01-01",
            now: now,
            calendar: cal,
            maxCatchUpDays: 3
        )
        #expect(days.count == 3)
        let lastDay = try #require(days.last)
        #expect(
            CalendarDayFormatter.yyyyMMdd(for: lastDay) == "2026-03-01"
        )
    }

    @Test("syncRecent uploads catch-up daily files")
    func syncRecentUploadsCatchUpDailies() async throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone.gmt
        let fixedDate = try #require(
            ISO8601DateFormatter().date(from: "2026-03-01T12:00:00Z")
        )
        let healthKit = CatchUpMockHealthKitService()
        healthKit.isHealthDataAvailable = true
        let api = StubHealthAPIClient()
        api.syncState = SyncState(
            lastSyncedAt: "2026-02-27T12:00:00Z",
            lastDailyExportDate: "2026-02-27",
            workoutQueryAnchor: nil,
            dailyBackfillOldestCompleted: "2022-11-02",
            notes: nil
        )
        let service = KBHealthSyncService(
            healthKit: healthKit,
            apiClient: api,
            clock: { fixedDate },
            calendar: cal,
            uploadBatchSize: 5
        )

        try await service.syncRecent()

        let dailyPaths = api.uploadedFiles
            .map(\.path)
            .filter { $0.hasPrefix("daily/") }
            .sorted()
        #expect(dailyPaths == [
            "daily/2026-02-28.json",
            "daily/2026-03-01.json"
        ])
    }
}

private final class CatchUpMockHealthKitService: HealthKitServiceProtocol {
    var isHealthDataAvailable = true
    var requiredReadTypes: Set<HKObjectType> = []

    func requestReadAuthorization() async throws {}

    func needsReadAuthorization() async -> Bool { false }

    func dailyAggregationInput(for date: Date) async throws
        -> DailyAggregationInput {
        DailyAggregationInput(
            date: CalendarDayFormatter.yyyyMMdd(for: date),
            steps: 0,
            distanceKm: 0,
            activeCalories: 0,
            basalCalories: 0,
            exerciseMinutes: 0,
            standHours: 0,
            restingHeartRate: nil,
            hrvValues: [],
            oxygenSaturationValues: [],
            heartRateValues: [],
            heartRateSummary: nil,
            sleep: nil,
            activityRings: nil,
            weightKg: nil,
            syncedAt: nil
        )
    }

    func makeDailyHealthData(from input: DailyAggregationInput)
        -> DailyHealthData {
        HealthKitService().makeDailyHealthData(from: input)
    }

    func makeWorkoutData(from input: WorkoutAggregationInput) -> WorkoutData {
        HealthKitService().makeWorkoutData(from: input)
    }

    func fetchWorkoutsIncremental(
        anchor: Data?,
        limit: Int
    ) async throws -> (workouts: [WorkoutAggregationInput], newAnchor: Data?) {
        ([], anchor)
    }
}
