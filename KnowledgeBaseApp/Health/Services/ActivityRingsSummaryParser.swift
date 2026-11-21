import Foundation
import HealthKit

enum ActivityRingsSummaryParser {
    static func parse(_ summary: HKActivitySummary) -> ActivityRingsSummary {
        let kcal = HKUnit.kilocalorie()
        let minutes = HKUnit.minute()
        let standCount = HKUnit.count()
        return ActivityRingsSummary(
            activeCalories: summary.activeEnergyBurned.doubleValue(for: kcal),
            activeCaloriesGoal: summary.activeEnergyBurnedGoal
                .doubleValue(for: kcal),
            exerciseMinutes: summary.appleExerciseTime
                .doubleValue(for: minutes),
            exerciseMinutesGoal: summary.appleExerciseTimeGoal
                .doubleValue(for: minutes),
            standHours: summary.appleStandHours.doubleValue(for: standCount),
            standHoursGoal: summary.appleStandHoursGoal
                .doubleValue(for: standCount)
        )
    }
}
