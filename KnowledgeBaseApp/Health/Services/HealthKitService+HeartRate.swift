import Foundation
import HealthKit

extension HealthKitService {
    func heartRateSamplesDuringWorkout(
        _ workout: HKWorkout
    ) async throws -> [WorkoutAggregationInput.HeartRateSample] {
        guard let hrType = HKQuantityType
            .quantityType(forIdentifier: .heartRate) else { return [] }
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
            let end = i + 1 < sorted.count
                ? sorted[i + 1].startDate : workout.endDate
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

extension Array where Element == Double {
    var averageOrNil: Double? {
        isEmpty ? nil : average
    }

    var average: Double {
        guard !isEmpty else { return 0 }
        return reduce(0, +) / Double(count)
    }
}
