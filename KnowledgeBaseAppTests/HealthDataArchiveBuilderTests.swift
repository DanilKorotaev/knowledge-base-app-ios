import HealthKit
@testable import KnowledgeBaseApp
import XCTest

final class HealthDataArchiveBuilderTests: XCTestCase {
    func testUnavailableHealthDataThrows() async {
        let health = ArchiveHealthKitMock()
        health.isHealthDataAvailable = false
        let builder
            = HealthDataArchiveBuilder(healthKit: health, calendar: Self.utc)
        let day = Self.day(2_026, 3, 1)
        do {
            _ = try await builder.buildArchive(
                dailyFrom: day,
                dailyTo: day,
                includeWorkouts: false
            )
            XCTFail("expected healthDataUnavailable")
        } catch HealthDataArchiveBuilderError.healthDataUnavailable {
        } catch {
            XCTFail("unexpected \(error)")
        }
    }

    func testFutureRangeThrowsEmptyArchive() async {
        let builder = HealthDataArchiveBuilder(
            healthKit: ArchiveHealthKitMock(),
            calendar: Self.utc
        )
        let future = Self.day(2_099, 1, 1)
        do {
            _ = try await builder
                .buildArchive(
                    dailyFrom: future,
                    dailyTo: future,
                    includeWorkouts: false
                )
            XCTFail("expected emptyArchive")
        } catch HealthDataArchiveBuilderError.emptyArchive {
        } catch {
            XCTFail("unexpected \(error)")
        }
    }

    func testBuildsZipWithDailyFileAndWorkout() async throws {
        let health = ArchiveHealthKitMock()
        health.workoutBatches
            = [(workouts: [Self.sampleWorkout], newAnchor: Data("anchor".utf8))]
        let builder
            = HealthDataArchiveBuilder(healthKit: health, calendar: Self.utc)
        let day = Self.day(2_026, 3, 1)
        let zipURL = try await builder
            .buildArchive(dailyFrom: day, dailyTo: day, includeWorkouts: true)
        defer { try? FileManager.default.removeItem(at: zipURL) }
        XCTAssertTrue(FileManager.default.fileExists(atPath: zipURL.path))
        let size = try FileManager.default
            .attributesOfItem(atPath: zipURL.path)[.size] as? NSNumber
        XCTAssertGreaterThan(size?.intValue ?? 0, 0)
        XCTAssertEqual(health.dailyRequests, 1)
        XCTAssertEqual(health.workoutRequests, 2)
    }

    private static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? calendar.timeZone
        return calendar
    }

    private static func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        utc.date(from: DateComponents(year: year, month: month, day: day))
            ?? Date()
    }

    private static var sampleWorkout: WorkoutAggregationInput {
        let start = day(2_026, 3, 1)
        return WorkoutAggregationInput(
            sourceIdentifier: "workout-1",
            date: "2026-03-01",
            startAt: start,
            endAt: start.addingTimeInterval(600),
            workoutType: "running",
            durationMinutes: 10,
            distanceKm: 1,
            elevationGainM: nil,
            averagePaceMinPerKm: nil,
            activeCalories: 40,
            totalCalories: 50,
            heartRateSamples: [],
            route: nil,
            linkedNote: nil,
            syncedAt: nil
        )
    }
}

private final class ArchiveHealthKitMock: HealthKitServiceProtocol {
    var isHealthDataAvailable = true
    var requiredReadTypes: Set<HKObjectType> = []
    var dailyRequests = 0
    var workoutRequests = 0
    var workoutBatches:
        [(workouts: [WorkoutAggregationInput], newAnchor: Data?)] = []

    func requestReadAuthorization() async throws {}

    func needsReadAuthorization() async -> Bool { false }

    func dailyAggregationInput(for date: Date) async throws
        -> DailyAggregationInput {
        dailyRequests += 1
        return DailyAggregationInput(
            date: CalendarDayFormatter.yyyyMMdd(for: date),
            steps: 100,
            distanceKm: 1,
            activeCalories: 10,
            basalCalories: 20,
            exerciseMinutes: 5,
            standHours: 2,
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
        workoutRequests += 1
        _ = anchor
        _ = limit
        if workoutBatches.isEmpty {
            return ([], nil)
        }
        let next = workoutBatches.removeFirst()
        return (next.workouts, next.newAnchor)
    }
}
