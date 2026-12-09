import Foundation
import Testing

@testable import Domain

struct ActiveWorkoutTests {
    private let bench = Exercise(
        id: 1, name: "Bench Press", muscleGroup: .chest, equipment: .barbell, type: .weightReps, isCustom: false
    )

    private func activeWorkout(
        sets: [WorkoutSet],
        previous: [WorkoutSet]?,
        targetReps: Int? = nil
    ) -> (ActiveWorkout, WorkoutExercise) {
        let workoutExercise = WorkoutExercise(
            id: 10, exercise: bench, position: 0, targetReps: targetReps, sets: sets
        )
        let workout = Workout(id: 1, startedAt: Date(timeIntervalSince1970: 0), exercises: [workoutExercise])
        let previousSets = previous.map { [bench.id: $0] } ?? [:]
        return (ActiveWorkout(workout: workout, previousSets: previousSets), workoutExercise)
    }

    @Test func prefersPreviousWorkoutSetAtSameIndex() {
        let previous = [
            WorkoutSet(id: 1, position: 0, weightKg: 60, reps: 8, completed: true),
            WorkoutSet(id: 2, position: 1, weightKg: 62.5, reps: 6, completed: true),
        ]
        let (active, exercise) = activeWorkout(
            sets: [WorkoutSet(id: 3, position: 0, weightKg: 70, reps: 5), WorkoutSet(id: 4, position: 1)],
            previous: previous
        )

        #expect(active.hint(for: exercise, setIndex: 0) == previous[0])
        #expect(active.hint(for: exercise, setIndex: 1) == previous[1])
        #expect(active.previousSet(exerciseId: bench.id, setIndex: 1) == previous[1])
    }

    @Test func withoutPreviousSetUsesEnteredValuesOfSetAboveEvenIfNotCompleted() {
        let above = WorkoutSet(id: 2, position: 1, weightKg: 70, reps: 5)
        let (active, exercise) = activeWorkout(
            sets: [WorkoutSet(id: 1, position: 0), above, WorkoutSet(id: 3, position: 2)],
            previous: [WorkoutSet(id: 9, position: 0, weightKg: 60, reps: 8, completed: true)]
        )

        #expect(active.hint(for: exercise, setIndex: 2) == above)
        #expect(active.previousSet(exerciseId: bench.id, setIndex: 2) == nil)
    }

    @Test func firstSetWithoutHistoryHasNoHint() {
        let (active, exercise) = activeWorkout(sets: [WorkoutSet(id: 1, position: 0)], previous: nil)

        #expect(active.hint(for: exercise, setIndex: 0) == nil)
        #expect(active.previousSet(exerciseId: bench.id, setIndex: 0) == nil)
    }

    // Hedef tekrar (rutinden başlatılmış antrenman)

    @Test func withTargetRepsAndNothingElseHintIsJustTheTargetReps() {
        let (active, exercise) = activeWorkout(
            sets: [WorkoutSet(id: 1, position: 0), WorkoutSet(id: 2, position: 1)],
            previous: nil,
            targetReps: 8
        )

        // Rutin setleri boş başlar: üstteki setin değeri yok, tekrarı da hedeften gelir.
        #expect(active.hint(for: exercise, setIndex: 0) == WorkoutSet(position: 0, reps: 8))
        #expect(active.hint(for: exercise, setIndex: 1) == WorkoutSet(id: 1, position: 0, reps: 8))
    }

    @Test func withTargetRepsFillsOnlyEmptyRepsOfSetAbove() {
        let weightOnly = WorkoutSet(id: 1, position: 0, weightKg: 70)
        let withReps = WorkoutSet(id: 2, position: 1, weightKg: 70, reps: 10)
        let (active, exercise) = activeWorkout(
            sets: [weightOnly, withReps, WorkoutSet(id: 3, position: 2)],
            previous: nil,
            targetReps: 8
        )

        #expect(active.hint(for: exercise, setIndex: 1) == WorkoutSet(id: 1, position: 0, weightKg: 70, reps: 8))
        #expect(active.hint(for: exercise, setIndex: 2) == withReps)
    }

    @Test func withTargetRepsStillPrefersPreviousWorkoutSet() {
        let previous = WorkoutSet(id: 9, position: 0, weightKg: 60, reps: 12, completed: true)
        let (active, exercise) = activeWorkout(
            sets: [WorkoutSet(id: 1, position: 0)], previous: [previous], targetReps: 8
        )

        #expect(active.hint(for: exercise, setIndex: 0) == previous)
    }
}
