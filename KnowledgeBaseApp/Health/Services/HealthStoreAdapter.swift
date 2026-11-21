import Foundation
import HealthKit

protocol HealthKitServiceProtocol {
    var isHealthDataAvailable: Bool { get }
    var requiredReadTypes: Set<HKObjectType> { get }
    func requestReadAuthorization() async throws
    /// True when the user still needs to grant read access (Health permission sheet not completed).
    func needsReadAuthorization() async -> Bool
    /// Fetches quantity aggregates, HR/HRV/SpO₂ samples, and sleep segments for the local calendar day containing `date`.
    func dailyAggregationInput(for date: Date) async throws
        -> DailyAggregationInput
    func makeDailyHealthData(from input: DailyAggregationInput)
        -> DailyHealthData
    func makeWorkoutData(from input: WorkoutAggregationInput) -> WorkoutData
    /// Incremental workouts via `HKAnchoredObjectQuery`. Pass `nil` anchor for the first run (full history in batches).
    func fetchWorkoutsIncremental(
        anchor: Data?,
        limit: Int
    ) async throws -> (workouts: [WorkoutAggregationInput], newAnchor: Data?)
}

enum HealthKitServiceError: Error, Equatable {
    case healthDataUnavailable
    case authorizationRequired
    case backgroundDeliveryEnableFailed
}

struct DailyAggregationInput: Equatable {
    var date: String
    var steps: Int
    var distanceKm: Double
    var activeCalories: Double
    var basalCalories: Double
    var exerciseMinutes: Double
    var standHours: Double
    var restingHeartRate: Double?
    var hrvValues: [Double]
    var oxygenSaturationValues: [Double]
    /// Discrete BPM samples for the day (optional); prefer `heartRateSummary` when from HKStatistics.
    var heartRateValues: [Double]
    var heartRateSummary: HeartRateStats?
    var sleep: SleepSummary?
    var activityRings: ActivityRingsSummary?
    /// Body mass in kilograms when measured that day.
    var weightKg: Double?
    var syncedAt: String?
}

struct WorkoutAggregationInput {
    struct HeartRateSample {
        var timestamp: Date
        var bpm: Double
        var durationMinutes: Double
    }

    var sourceIdentifier: String
    var date: String
    var startAt: Date
    var endAt: Date
    var workoutType: String
    var durationMinutes: Double
    var distanceKm: Double?
    var elevationGainM: Double?
    var averagePaceMinPerKm: Double?
    var activeCalories: Double?
    var totalCalories: Double?
    var heartRateSamples: [HeartRateSample]
    var route: WorkoutRouteExport?
    var linkedNote: String?
    var syncedAt: String?
}

protocol HealthStoreProtocol {
    var isHealthDataAvailable: Bool { get }
    func requestAuthorization(
        toShare typesToShare: Set<HKSampleType>?,
        read typesToRead: Set<HKObjectType>?
    ) async throws
    func readAuthorizationRequestStatus(
        read typesToRead: Set<HKObjectType>
    ) async throws -> HKAuthorizationRequestStatus
}

/// HealthKit APIs needed for background delivery and observer queries (same `HKHealthStore` as reads).
protocol HKBackgroundCapableHealthStore: AnyObject, HealthStoreProtocol {
    func enableBackgroundDelivery(
        for objectType: HKObjectType,
        frequency: HKUpdateFrequency
    ) async throws
    func disableBackgroundDelivery(for objectType: HKObjectType) async throws
    func execute(query: HKQuery)
    func stop(query: HKQuery)
}

final class HealthStoreAdapter: HKBackgroundCapableHealthStore {
    static let shared = HealthStoreAdapter()

    private let healthStore = HKHealthStore()

    private init() {}

    var isHealthDataAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    func requestAuthorization(
        toShare typesToShare: Set<HKSampleType>?,
        read typesToRead: Set<HKObjectType>?
    ) async throws {
        let _: Void
            = try await withCheckedThrowingContinuation { continuation in
                healthStore.requestAuthorization(
                    toShare: typesToShare,
                    read: typesToRead
                ) { _, error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: ())
                    }
                }
            }
    }

    func readAuthorizationRequestStatus(
        read typesToRead: Set<HKObjectType>
    ) async throws -> HKAuthorizationRequestStatus {
        try await withCheckedThrowingContinuation { continuation in
            healthStore.getRequestStatusForAuthorization(
                toShare: Set<HKSampleType>(),
                read: typesToRead
            ) { status, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: status)
                }
            }
        }
    }

    func enableBackgroundDelivery(
        for objectType: HKObjectType,
        frequency: HKUpdateFrequency
    ) async throws {
        let _: Void
            = try await withCheckedThrowingContinuation { continuation in
                healthStore
                    .enableBackgroundDelivery(
                        for: objectType,
                        frequency: frequency
                    ) { success, error in
                        if let error {
                            continuation.resume(throwing: error)
                        } else if success {
                            continuation.resume(returning: ())
                        } else {
                            continuation.resume(
                                throwing: HealthKitServiceError
                                    .backgroundDeliveryEnableFailed
                            )
                        }
                    }
            }
    }

    func disableBackgroundDelivery(for objectType: HKObjectType) async throws {
        let _: Void
            = try await withCheckedThrowingContinuation { continuation in
                healthStore.disableBackgroundDelivery(
                    for: objectType
                ) { success, error in
                        if let error {
                            continuation.resume(throwing: error)
                        } else if success {
                            continuation.resume(returning: ())
                        } else {
                            continuation
                                .resume(
                                    throwing: HealthKitServiceError
                                        .backgroundDeliveryEnableFailed
                                )
                        }
                }
            }
    }

    func execute(query: HKQuery) {
        healthStore.execute(query)
    }

    func stop(query: HKQuery) {
        healthStore.stop(query)
    }
}

protocol WorkoutRouteProviding: AnyObject {
    func loadWorkoutRoute(for workout: HKWorkout) async throws
        -> WorkoutRouteExport?
    func dateOfBirth() -> Date?
}

extension HealthStoreAdapter: WorkoutRouteProviding {
    func loadWorkoutRoute(for workout: HKWorkout) async throws
        -> WorkoutRouteExport? {
        try await WorkoutRouteLoader.loadRoute(for: workout, store: healthStore)
    }

    func dateOfBirth() -> Date? {
        guard let components = try? healthStore.dateOfBirthComponents(),
              let date = Calendar.current.date(from: components) else {
            return nil
        }
        return date
    }
}
