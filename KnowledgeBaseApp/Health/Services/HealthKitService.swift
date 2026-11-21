import Foundation
import HealthKit

/// Reads samples from HealthKit and manages authorization.
final class HealthKitService: HealthKitServiceProtocol {
    private let healthStore: HealthStoreProtocol
    private let queryStore: DailyHealthKitDataProviding
    private let workoutAnchorStore: WorkoutAnchoredQueryProviding
    private let routeProvider: WorkoutRouteProviding
    private let calendar: Calendar

    init(
        healthStore: HealthStoreProtocol = HealthStoreAdapter.shared,
        queryStore: DailyHealthKitDataProviding? = nil,
        workoutAnchorStore: WorkoutAnchoredQueryProviding? = nil,
        routeProvider: WorkoutRouteProviding? = nil,
        calendar: Calendar = .current
    ) {
        self.healthStore = healthStore
        self.queryStore = queryStore ?? (healthStore as? DailyHealthKitDataProviding) ?? HealthStoreAdapter.shared
        self.workoutAnchorStore = workoutAnchorStore
            ?? (healthStore as? WorkoutAnchoredQueryProviding)
            ?? HealthStoreAdapter.shared
        self.routeProvider = routeProvider
            ?? (healthStore as? WorkoutRouteProviding)
            ?? HealthStoreAdapter.shared
        self.calendar = calendar
    }

    var isHealthDataAvailable: Bool {
        healthStore.isHealthDataAvailable
    }

    var requiredReadTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = [HKObjectType.workoutType(), HKSeriesType.workoutRoute()]
        [
            HKObjectType.quantityType(forIdentifier: .stepCount),
            HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning),
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned),
            HKObjectType.quantityType(forIdentifier: .basalEnergyBurned),
            HKObjectType.quantityType(forIdentifier: .heartRate),
            HKObjectType.quantityType(forIdentifier: .restingHeartRate),
            HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN),
            HKObjectType.quantityType(forIdentifier: .oxygenSaturation),
            HKObjectType.quantityType(forIdentifier: .appleExerciseTime),
            HKObjectType.quantityType(forIdentifier: .appleStandTime),
            HKObjectType.quantityType(forIdentifier: .bodyMass),
            HKObjectType.categoryType(forIdentifier: .sleepAnalysis)
        ]
        .compactMap { $0 }
        .forEach { types.insert($0) }
        types.insert(HKObjectType.activitySummaryType())
        return types
    }

    func requestReadAuthorization() async throws {
        guard isHealthDataAvailable else {
            throw HealthKitServiceError.healthDataUnavailable
        }
        try await healthStore.requestAuthorization(toShare: nil, read: requiredReadTypes)
    }

    func needsReadAuthorization() async -> Bool {
        guard isHealthDataAvailable else { return false }
        do {
            let status = try await healthStore.readAuthorizationRequestStatus(read: requiredReadTypes)
            return status == .shouldRequest
        } catch {
            return true
        }
    }

    func dailyAggregationInput(for date: Date) async throws -> DailyAggregationInput {
        guard isHealthDataAvailable else {
            throw HealthKitServiceError.healthDataUnavailable
        }
        if await needsReadAuthorization() {
            throw HealthKitServiceError.authorizationRequired
        }
        let dayStart = calendar.startOfDay(for: date)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else {
            throw HealthKitServiceError.healthDataUnavailable
        }
        let dayKey = CalendarDayFormatter.yyyyMMddLocalDay(containing: date, calendar: calendar)
        let syncedAt = CalendarDayFormatter.iso8601UTCSeconds(from: Date())

        let movement = try await dailyMovementTotals(from: dayStart, to: dayEnd)

        let restingHeartRate = try await discreteAverage(
            .restingHeartRate,
            unit: HKUnit.count().unitDivided(by: HKUnit.minute()),
            from: dayStart,
            to: dayEnd
        )

        let hrvValues = try await hrvSampleValues(from: dayStart, to: dayEnd)
        let oxygenSaturationValues = try await oxygenSamplePercents(from: dayStart, to: dayEnd)
        let heartRateSummary = try await heartRateStatistics(from: dayStart, to: dayEnd)

        let sleep = try await sleepSummary(dayStart: dayStart, dayEnd: dayEnd)

        let activityRings = try await activityRingsSummary(for: dayStart)
        let weightKg = try await bodyMassKg(from: dayStart, to: dayEnd)

        return DailyAggregationInput(
            date: dayKey,
            steps: movement.steps,
            distanceKm: movement.distanceKm,
            activeCalories: movement.activeCalories,
            basalCalories: movement.basalCalories,
            exerciseMinutes: movement.exerciseMinutes,
            standHours: movement.standHours,
            restingHeartRate: restingHeartRate,
            hrvValues: hrvValues,
            oxygenSaturationValues: oxygenSaturationValues,
            heartRateValues: [],
            heartRateSummary: heartRateSummary,
            sleep: sleep,
            activityRings: activityRings,
            weightKg: weightKg,
            syncedAt: syncedAt
        )
    }

    private struct DailyMovementTotals {
        let steps: Int
        let distanceKm: Double
        let activeCalories: Double
        let basalCalories: Double
        let exerciseMinutes: Double
        let standHours: Double
    }

    private func dailyMovementTotals(
        from dayStart: Date,
        to dayEnd: Date
    ) async throws -> DailyMovementTotals {
        let steps = Int(
            try await cumulativeSum(.stepCount, unit: HKUnit.count(), from: dayStart, to: dayEnd).rounded()
        )
        let distanceMeters = try await cumulativeSum(
            .distanceWalkingRunning,
            unit: HKUnit.meter(),
            from: dayStart,
            to: dayEnd
        )
        let activeCalories = try await cumulativeSum(
            .activeEnergyBurned,
            unit: HKUnit.kilocalorie(),
            from: dayStart,
            to: dayEnd
        )
        let basalCalories = try await cumulativeSum(
            .basalEnergyBurned,
            unit: HKUnit.kilocalorie(),
            from: dayStart,
            to: dayEnd
        )
        let exerciseMinutes = try await cumulativeSum(
            .appleExerciseTime,
            unit: HKUnit.minute(),
            from: dayStart,
            to: dayEnd
        )
        let standHours = try await cumulativeSum(
            .appleStandTime,
            unit: HKUnit.hour(),
            from: dayStart,
            to: dayEnd
        )
        return DailyMovementTotals(
            steps: steps,
            distanceKm: distanceMeters / 1_000.0,
            activeCalories: activeCalories,
            basalCalories: basalCalories,
            exerciseMinutes: exerciseMinutes,
            standHours: standHours
        )
    }

    private func sleepSummary(dayStart: Date, dayEnd: Date) async throws -> SleepSummary? {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            return nil
        }
        let sleepQueryStart = calendar.date(byAdding: .hour, value: -14, to: dayStart) ?? dayStart
        let sleepSamples = try await queryStore.categorySamples(
            for: sleepType,
            from: sleepQueryStart,
            to: dayEnd
        )
        let summary = DailyMetricsSleepAggregator.buildSummary(
            categorySamples: sleepSamples,
            dayStart: dayStart,
            dayEnd: dayEnd
        )
        guard var summary, let segments = summary.segments,
              let window = DailyMetricsSleepAggregator.sleepWindow(from: segments)
        else {
            return summary
        }
        summary.heartRate = try await heartRateStatistics(from: window.start, to: window.end)
        return summary
    }

    private func bodyMassKg(from start: Date, to end: Date) async throws -> Double? {
        guard let type = HKQuantityType.quantityType(forIdentifier: .bodyMass) else { return nil }
        let samples = try await queryStore.quantitySamples(for: type, from: start, to: end)
        guard let last = samples.last else { return nil }
        let kg = last.quantity.doubleValue(for: HKUnit.gramUnit(with: .kilo))
        return kg > 0 ? kg : nil
    }

    private func activityRingsSummary(for dayStart: Date) async throws -> ActivityRingsSummary? {
        guard let summary = try await queryStore.activitySummary(for: dayStart, calendar: calendar) else {
            return nil
        }
        return ActivityRingsSummaryParser.parse(summary)
    }

    private func cumulativeSum(
        _ identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        from start: Date,
        to end: Date
    ) async throws -> Double {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return 0 }
        let stats = try await queryStore.statistics(
            for: type,
            from: start,
            to: end,
            options: [.cumulativeSum]
        )
        return stats?.sumQuantity()?.doubleValue(for: unit) ?? 0
    }
}

extension HealthKitService {
    private func discreteAverage(
        _ identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        from start: Date,
        to end: Date
    ) async throws -> Double? {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return nil }
        let stats = try await queryStore.statistics(
            for: type,
            from: start,
            to: end,
            options: [.discreteAverage]
        )
        guard let q = stats?.averageQuantity() else { return nil }
        let v = q.doubleValue(for: unit)
        return v > 0 ? v : nil
    }

    private func hrvSampleValues(from start: Date, to end: Date) async throws -> [Double] {
        guard let type = HKQuantityType.quantityType(forIdentifier: .heartRateVariabilitySDNN) else { return [] }
        let ms = HKUnit.secondUnit(with: .milli)
        let samples = try await queryStore.quantitySamples(for: type, from: start, to: end)
        return samples.map { $0.quantity.doubleValue(for: ms) }
    }

    private func oxygenSamplePercents(from start: Date, to end: Date) async throws -> [Double] {
        guard let type = HKQuantityType.quantityType(forIdentifier: .oxygenSaturation) else { return [] }
        let percent = HKUnit.percent()
        let samples = try await queryStore.quantitySamples(for: type, from: start, to: end)
        return samples.map { Self.spo2FractionToPercent($0.quantity.doubleValue(for: percent)) }
    }

    private static func spo2FractionToPercent(_ value: Double) -> Double {
        if value > 0, value <= 1.0 {
            return value * 100.0
        }
        return value
    }

    private func heartRateStatistics(from start: Date, to end: Date) async throws -> HeartRateStats? {
        guard let type = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return nil }
        let bpm = HKUnit.count().unitDivided(by: HKUnit.minute())
        let stats = try await queryStore.statistics(
            for: type,
            from: start,
            to: end,
            options: [.discreteMin, .discreteMax, .discreteAverage]
        )
        guard let s = stats else { return nil }
        let minV = s.minimumQuantity()?.doubleValue(for: bpm)
        let maxV = s.maximumQuantity()?.doubleValue(for: bpm)
        let avgV = s.averageQuantity()?.doubleValue(for: bpm)
        guard let minV, let maxV, let avgV else { return nil }
        return HeartRateStats(min: minV, max: maxV, average: avgV)
    }

    func makeDailyHealthData(from input: DailyAggregationInput) -> DailyHealthData {
        let heartRateStats: HeartRateStats?
        if let summary = input.heartRateSummary {
            heartRateStats = summary
        } else if !input.heartRateValues.isEmpty {
            heartRateStats = HeartRateStats(
                min: input.heartRateValues.min() ?? 0,
                max: input.heartRateValues.max() ?? 0,
                average: input.heartRateValues.average
            )
        } else {
            heartRateStats = nil
        }

        return DailyHealthData(
            date: input.date,
            steps: input.steps,
            distanceKm: input.distanceKm,
            activeCalories: input.activeCalories,
            basalCalories: input.basalCalories,
            totalCalories: input.activeCalories + input.basalCalories,
            exerciseMinutes: input.exerciseMinutes,
            standHours: input.standHours,
            restingHeartRate: input.restingHeartRate,
            hrvAverage: input.hrvValues.averageOrNil,
            oxygenSaturationAverage: input.oxygenSaturationValues.averageOrNil,
            heartRate: heartRateStats,
            sleep: input.sleep,
            activityRings: input.activityRings,
            weightKg: input.weightKg,
            syncedAt: input.syncedAt
        )
    }

    func fetchWorkoutsIncremental(anchor: Data?, limit: Int) async throws -> (
        workouts: [WorkoutAggregationInput],
        newAnchor: Data?
    ) {
        guard isHealthDataAvailable else {
            throw HealthKitServiceError.healthDataUnavailable
        }
        if await needsReadAuthorization() {
            throw HealthKitServiceError.authorizationRequired
        }
        let hkAnchor: HKQueryAnchor?
        if let anchor = anchor {
            hkAnchor = try HKQueryAnchorCoder.decode(anchor)
        } else {
            hkAnchor = nil
        }
        let batchLimit = max(1, limit)
        let (workouts, newAnchor) = try await workoutAnchorStore.fetchWorkouts(anchor: hkAnchor, limit: batchLimit)
        var inputs: [WorkoutAggregationInput] = []
        inputs.reserveCapacity(workouts.count)
        for workout in workouts {
            inputs.append(try await workoutAggregationInput(from: workout))
        }
        let newData = try newAnchor.map { try HKQueryAnchorCoder.encode($0) }
        return (workouts: inputs, newAnchor: newData)
    }

    func makeWorkoutData(from input: WorkoutAggregationInput) -> WorkoutData {
        let averageHeartRate = input.heartRateSamples.isEmpty ? nil : input.heartRateSamples.map(\.bpm).average
        let maxHeartRate = input.heartRateSamples.map(\.bpm).max()
        let maxHRForZones = HeartRateZoneCalculator.estimatedMaxHeartRate(
            dateOfBirth: routeProvider.dateOfBirth(),
            referenceDate: input.endAt
        )
        let zoneSamples = input.heartRateSamples.map {
            HeartRateZoneCalculator.TimedSample(bpm: $0.bpm, durationMinutes: $0.durationMinutes)
        }
        let zones = HeartRateZoneCalculator.summarize(samples: zoneSamples, maxHeartRateBpm: maxHRForZones)
        let timeline = input.heartRateSamples.map {
            HeartRateSamplePoint(
                timestamp: CalendarDayFormatter.iso8601UTCSeconds(from: $0.timestamp),
                bpm: $0.bpm
            )
        }

        return WorkoutData(
            sourceIdentifier: input.sourceIdentifier,
            date: input.date,
            startAt: CalendarDayFormatter.iso8601UTCSeconds(from: input.startAt),
            endAt: CalendarDayFormatter.iso8601UTCSeconds(from: input.endAt),
            workoutType: input.workoutType,
            durationMinutes: input.durationMinutes,
            distanceKm: input.distanceKm,
            elevationGainM: input.elevationGainM,
            averagePaceMinPerKm: input.averagePaceMinPerKm,
            activeCalories: input.activeCalories,
            totalCalories: input.totalCalories,
            averageHeartRate: averageHeartRate,
            maxHeartRate: maxHeartRate,
            heartRateZones: zones,
            heartRateSamples: timeline.isEmpty ? nil : timeline,
            route: input.route,
            linkedNote: input.linkedNote,
            syncedAt: input.syncedAt
        )
    }

    private func workoutAggregationInput(from workout: HKWorkout) async throws -> WorkoutAggregationInput {
        let syncedAt = CalendarDayFormatter.iso8601UTCSeconds(from: Date())
        let dayKey = CalendarDayFormatter.yyyyMMddLocalDay(containing: workout.startDate, calendar: calendar)
        let heartRateSamples = try await heartRateSamplesDuringWorkout(workout)
        let distanceKm = workout.totalDistance.map { $0.doubleValue(for: HKUnit.meter()) / 1_000.0 }
        let activeCalories: Double? = {
            guard let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned),
                  let sum = workout.statistics(for: energyType)?.sumQuantity()
            else { return nil }
            return sum.doubleValue(for: .kilocalorie())
        }()
        let durationMinutes = workout.duration / 60.0
        let elevationGainM = workout.metadata?[HKMetadataKeyElevationAscended] as? Double
        let averagePaceMinPerKm: Double?
        if let distanceKm, distanceKm > 0, durationMinutes > 0 {
            averagePaceMinPerKm = durationMinutes / distanceKm
        } else {
            averagePaceMinPerKm = nil
        }
        let route = try? await routeProvider.loadWorkoutRoute(for: workout)

        return WorkoutAggregationInput(
            sourceIdentifier: workout.uuid.uuidString,
            date: dayKey,
            startAt: workout.startDate,
            endAt: workout.endDate,
            workoutType: WorkoutTypeSlug.snakeCase(workout.workoutActivityType),
            durationMinutes: durationMinutes,
            distanceKm: distanceKm,
            elevationGainM: elevationGainM,
            averagePaceMinPerKm: averagePaceMinPerKm,
            activeCalories: activeCalories,
            totalCalories: activeCalories,
            heartRateSamples: heartRateSamples,
            route: route,
            linkedNote: nil,
            syncedAt: syncedAt
        )
    }

    private func heartRateSamplesDuringWorkout(
        _ workout: HKWorkout
    ) async throws -> [WorkoutAggregationInput.HeartRateSample] {
        guard let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return [] }
        let samples = try await queryStore.quantitySamples(
            for: hrType,
            from: workout.startDate,
            to: workout.endDate
        )
        let bpmUnit = HKUnit.count().unitDivided(by: HKUnit.minute())
        let sorted = samples.sorted { $0.startDate < $1.startDate }
        var result: [WorkoutAggregationInput.HeartRateSample] = []
        for i in sorted.indices {
            let start = sorted[i].startDate
            let end = i + 1 < sorted.count ? sorted[i + 1].startDate : workout.endDate
            let minutes = max(0, end.timeIntervalSince(start) / 60.0)
            let bpm = sorted[i].quantity.doubleValue(for: bpmUnit)
            result.append(
                WorkoutAggregationInput.HeartRateSample(
                    timestamp: start,
                    bpm: bpm,
                    durationMinutes: minutes
                )
            )
        }
        return result
    }
}

private extension Array where Element == Double {
    var averageOrNil: Double? {
        isEmpty ? nil : average
    }

    var average: Double {
        guard !isEmpty else { return 0 }
        return reduce(0, +) / Double(count)
    }
}

private enum ActivityRingsSummaryParser {
    static func parse(_ summary: HKActivitySummary) -> ActivityRingsSummary {
        let kcal = HKUnit.kilocalorie()
        let minutes = HKUnit.minute()
        let standCount = HKUnit.count()
        return ActivityRingsSummary(
            activeCalories: summary.activeEnergyBurned.doubleValue(for: kcal),
            activeCaloriesGoal: summary.activeEnergyBurnedGoal.doubleValue(for: kcal),
            exerciseMinutes: summary.appleExerciseTime.doubleValue(for: minutes),
            exerciseMinutesGoal: summary.appleExerciseTimeGoal.doubleValue(for: minutes),
            standHours: summary.appleStandHours.doubleValue(for: standCount),
            standHoursGoal: summary.appleStandHoursGoal.doubleValue(for: standCount)
        )
    }
}
