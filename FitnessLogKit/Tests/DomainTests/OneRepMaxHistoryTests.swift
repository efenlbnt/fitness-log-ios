import Foundation
import Testing

@testable import Domain

struct OneRepMaxHistoryTests {
    private let calendar = utcCalendar()

    @Test func rangeStartGoesBackOneMonthThreeMonthsOrOneYearToMidnight() {
        let today = at("2026-12-04", hour: 15)

        #expect(ProgressRange.month.startDate(today: today, calendar: calendar) == at("2026-11-04", hour: 0))
        #expect(ProgressRange.threeMonths.startDate(today: today, calendar: calendar) == at("2026-09-04", hour: 0))
        #expect(ProgressRange.year.startDate(today: today, calendar: calendar) == at("2025-12-04", hour: 0))
        #expect(ProgressRange.all.startDate(today: today, calendar: calendar) == nil)
    }

    @Test func rangeStartOnADayTheEarlierMonthDoesNotHaveIsThatMonthsLastDay() {
        func start(_ range: ProgressRange, _ today: String) -> Date? {
            range.startDate(today: at(today), calendar: calendar)
        }

        #expect(start(.month, "2026-03-31") == at("2026-02-28", hour: 0))
        #expect(start(.month, "2028-03-31") == at("2028-02-29", hour: 0))
        #expect(start(.threeMonths, "2026-07-31") == at("2026-04-30", hour: 0))
        #expect(start(.year, "2028-02-29") == at("2027-02-28", hour: 0))
        #expect(start(.month, "2026-01-15") == at("2025-12-15", hour: 0))
    }

    @Test func historyHasOnePointPerWorkoutWithItsBestSetOldestFirst() {
        let workouts = [
            // 1RM 100 × (1 + 5/30) ≈ 116.67, 110'luk tekliden iyi.
            finishedWorkout(2, at("2026-11-04"), (bench, [lift(110, 1), lift(100, 5)])),
            finishedWorkout(1, at("2026-11-02"), (bench, [lift(90, 3)]), (squat, [lift(140, 5)])),
            finishedWorkout(3, at("2026-11-06"), (squat, [lift(140, 5)])),
        ]

        let history = OneRepMaxPoint.history(in: workouts, exerciseId: bench.id, from: nil)

        #expect(history.map(\.workoutId) == [1, 2])
        #expect(history.map(\.date) == [at("2026-11-02"), at("2026-11-04")])
        let expected = [estimatedOneRepMaxKg(weightKg: 90, reps: 3), estimatedOneRepMaxKg(weightKg: 100, reps: 5)]
        #expect(history.map(\.oneRepMaxKg) == expected)
    }

    @Test func historyIsEmptyWithoutScoringWeightRepsSets() {
        let workouts = [
            finishedWorkout(1, at("2026-11-02"), (bench, [lift(100, 5, completed: false)]), (pullUp, [lift(20, 8)]))
        ]

        #expect(OneRepMaxPoint.history(in: workouts, exerciseId: bench.id, from: nil).isEmpty)
        #expect(OneRepMaxPoint.history(in: workouts, exerciseId: pullUp.id, from: nil).isEmpty)
        #expect(OneRepMaxPoint.history(in: [], exerciseId: bench.id, from: nil).isEmpty)
    }

    @Test func historyFromRangeStartIsInclusive() {
        let start = ProgressRange.month.startDate(today: at("2026-12-04"), calendar: calendar)
        let workouts = [
            finishedWorkout(1, at("2026-11-03", hour: 23), (bench, [lift(100, 1)])),
            finishedWorkout(2, at("2026-11-04", hour: 0), (bench, [lift(100, 1)])),
            finishedWorkout(3, at("2026-12-04", hour: 10), (bench, [lift(100, 1)])),
        ]

        #expect(OneRepMaxPoint.history(in: workouts, exerciseId: bench.id, from: start).map(\.workoutId) == [2, 3])
    }
}
