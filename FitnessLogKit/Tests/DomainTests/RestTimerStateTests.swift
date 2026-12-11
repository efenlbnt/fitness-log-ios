import Foundation
import Testing

@testable import Domain

struct RestTimerStateTests {
    private let start = Date(timeIntervalSince1970: 1_700_000_000)

    @Test func startedEndsAfterTheDuration() {
        let state = RestTimerState.started(durationSec: 90, now: start)

        #expect(state == RestTimerState(endsAt: start.addingTimeInterval(90), totalSec: 90))
        #expect(state.remainingSec(now: start) == 90)
        #expect(!state.isFinished(now: start))
    }

    @Test func remainingSecondsRoundUpAndStopAtZero() {
        let state = RestTimerState.started(durationSec: 90, now: start)

        #expect(state.remainingSec(now: start.addingTimeInterval(0.4)) == 90)
        #expect(state.remainingSec(now: start.addingTimeInterval(89.001)) == 1)
        #expect(state.remainingSec(now: start.addingTimeInterval(90)) == 0)
        #expect(state.remainingSec(now: start.addingTimeInterval(500)) == 0)
        #expect(state.isFinished(now: start.addingTimeInterval(90)))
    }

    @Test func adjustMovesTheEndAndTotal() {
        let state = RestTimerState.started(durationSec: 90, now: start)
        let now = start.addingTimeInterval(10)

        let longer = state.adjusted(bySec: RestTimerState.adjustStepSec, now: now)
        let shorter = state.adjusted(bySec: -RestTimerState.adjustStepSec, now: now)

        #expect(longer == RestTimerState(endsAt: start.addingTimeInterval(105), totalSec: 105))
        #expect(shorter == RestTimerState(endsAt: start.addingTimeInterval(75), totalSec: 75))
    }

    @Test func adjustNeverEndsBeforeNowOrGoesBelowZeroTotal() {
        let now = start.addingTimeInterval(5)
        let state = RestTimerState.started(durationSec: 10, now: start)

        let adjusted = state.adjusted(bySec: -15, now: now)

        #expect(adjusted == RestTimerState(endsAt: now, totalSec: 0))
        #expect(adjusted.isFinished(now: now))
    }

    @Test func adjustIgnoresFinishedTimer() {
        let state = RestTimerState.started(durationSec: 10, now: start)

        #expect(state.adjusted(bySec: 15, now: start.addingTimeInterval(10)) == state)
    }

    @Test func restSecUsesExerciseRestOrDefault() {
        let exercise = Exercise(
            name: "Plank", muscleGroup: .core, equipment: .bodyweight, type: .duration, isCustom: false)
        func restSec(_ exerciseRest: Int?, default defaultRest: Int) -> Int {
            RestTimerState.restSec(
                for: WorkoutExercise(exercise: exercise, position: 0, restSec: exerciseRest),
                defaultRestSec: defaultRest)
        }

        #expect(restSec(nil, default: 90) == 90)
        #expect(restSec(nil, default: 150) == 150)
        #expect(restSec(nil, default: 0) == 0)
        // Egzersizin (rutinden gelen) dinlenmesi önceliklidir.
        #expect(restSec(60, default: 150) == 60)
        #expect(restSec(0, default: 150) == 0)
    }
}
