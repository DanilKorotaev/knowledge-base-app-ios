import BackgroundTasks
import Foundation
import HealthKit
import UIKit

/// Schedules BG tasks + HealthKit observers and runs `syncRecent` when allowed.
@MainActor
final class HealthBackgroundSyncCoordinator {
    static let shared = HealthBackgroundSyncCoordinator()

    private let registrar: HealthKitBGObserverRegistering
    private let makeSyncService: () -> KBHealthSyncService?
    private let minInterval: TimeInterval
    private var syncTask: Task<Void, Never>?
    private var didRegisterTasks = false

    init(
        registrar: HealthKitBGObserverRegistering
            = HealthKitBackgroundObserverRegistrar(),
        makeSyncService: (() -> KBHealthSyncService?)? = nil,
        minInterval: TimeInterval = 15 * 60
    ) {
        self.registrar = registrar
        self.makeSyncService = makeSyncService ?? {
            HealthBackgroundSyncCoordinator.makeDefaultSyncService()
        }
        self.minInterval = minInterval
    }

    /// Call once from `application(_:didFinishLaunchingWithOptions:)`.
    func registerBackgroundTasksIfNeeded() {
        guard !didRegisterTasks else { return }
        didRegisterTasks = true

        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: HealthBackgroundTaskIdentifier.refresh,
            using: nil
        ) { task in
            guard let refresh = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            Task { @MainActor in
                await HealthBackgroundSyncCoordinator.shared
                    .handleAppRefresh(refresh)
            }
        }

        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: HealthBackgroundTaskIdentifier.processing,
            using: nil
        ) { task in
            guard let processing = task as? BGProcessingTask else {
                task.setTaskCompleted(success: false)
                return
            }
            Task { @MainActor in
                await HealthBackgroundSyncCoordinator.shared
                    .handleProcessing(processing)
            }
        }
    }

    /// Honor the Health tab / sync toggle: schedule + observe, or tear down.
    func applyPreferences() {
        registerBackgroundTasksIfNeeded()
        guard HealthSyncPreferences.isSyncEnabled else {
            syncTask?.cancel()
            syncTask = nil
            Task { await registrar.stopObserving() }
            return
        }
        scheduleRefresh()
        Task { await startObserversIfPossible() }
    }

    /// Foreground / unlock path (HealthKit needs unlocked device).
    func syncOnBecomeActiveIfNeeded() {
        guard HealthSyncPreferences.isSyncEnabled else { return }
        guard AuthSessionStore.shared.isAuthenticated else { return }
        Task { await runSync(reason: "active", force: false) }
    }

    func scheduleRefresh() {
        guard HealthSyncPreferences.isSyncEnabled else { return }
        let request = BGAppRefreshTaskRequest(
            identifier: HealthBackgroundTaskIdentifier.refresh
        )
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            HealthSyncLogger.background(
                "schedule refresh failed: \(error.localizedDescription)"
            )
        }

        let processing = BGProcessingTaskRequest(
            identifier: HealthBackgroundTaskIdentifier.processing
        )
        processing.requiresNetworkConnectivity = true
        processing.requiresExternalPower = false
        processing.earliestBeginDate = Date(timeIntervalSinceNow: 60 * 60)
        do {
            try BGTaskScheduler.shared.submit(processing)
        } catch {
            HealthSyncLogger.background(
                "schedule processing failed: \(error.localizedDescription)"
            )
        }
    }

    private func handleAppRefresh(_ task: BGAppRefreshTask) async {
        scheduleRefresh()
        let work = Task { await runSync(reason: "bg-refresh", force: false) }
        task.expirationHandler = { work.cancel() }
        let ok = await work.value
        task.setTaskCompleted(success: ok)
    }

    private func handleProcessing(_ task: BGProcessingTask) async {
        scheduleRefresh()
        let work = Task { await runSync(reason: "bg-processing", force: true) }
        task.expirationHandler = { work.cancel() }
        let ok = await work.value
        task.setTaskCompleted(success: ok)
    }

    @discardableResult
    private func runSync(reason: String, force: Bool) async -> Bool {
        if syncTask != nil {
            HealthSyncLogger.background("skip \(reason): already running")
            return false
        }
        if !force,
           let last = SyncRunStore.lastSuccessfulSyncAt,
           Date().timeIntervalSince(last) < minInterval {
            HealthSyncLogger.background("skip \(reason): recent success")
            return true
        }
        guard let service = makeSyncService() else {
            HealthSyncLogger.background("skip \(reason): no API client")
            return false
        }

        let task = Task<Bool, Never> {
            var backgroundTaskID = UIBackgroundTaskIdentifier.invalid
            backgroundTaskID = UIApplication.shared.beginBackgroundTask(
                withName: "HealthBackgroundSync"
            ) {
                if backgroundTaskID != .invalid {
                    UIApplication.shared.endBackgroundTask(backgroundTaskID)
                    backgroundTaskID = .invalid
                }
            }
            defer {
                if backgroundTaskID != .invalid {
                    UIApplication.shared.endBackgroundTask(backgroundTaskID)
                }
            }
            do {
                HealthSyncLogger.background("sync START reason=\(reason)")
                try await service.syncRecent()
                HealthSyncLogger.background("sync DONE reason=\(reason)")
                return true
            } catch {
                HealthSyncLogger.background(
                    "sync FAIL reason=\(reason): "
                        + error.localizedDescription
                )
                return false
            }
        }
        syncTask = Task { _ = await task.value }
        let ok = await task.value
        syncTask = nil
        return ok
    }

    private func startObserversIfPossible() async {
        guard HealthSyncPreferences.isSyncEnabled else { return }
        var types: [HKSampleType] = [HKObjectType.workoutType()]
        if let steps = HKObjectType.quantityType(forIdentifier: .stepCount) {
            types.append(steps)
        }
        do {
            try await registrar.startObserving(
                sampleTypes: types
            ) { completion in
                Task { @MainActor in
                    _ = await HealthBackgroundSyncCoordinator.shared
                        .runSync(reason: "hk-observer", force: false)
                    completion()
                }
            }
            HealthSyncLogger.background("observers started")
        } catch {
            HealthSyncLogger.background(
                "observers failed: \(error.localizedDescription)"
            )
        }
    }

    private static func makeDefaultSyncService() -> KBHealthSyncService? {
        guard AuthSessionStore.shared.isAuthenticated else { return nil }
        guard let api = URLSessionHealthAPIClient() else { return nil }
        return KBHealthSyncService(apiClient: api)
    }
}
