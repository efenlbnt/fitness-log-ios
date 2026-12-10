import Foundation
import Testing

@testable import Domain

struct WorkoutStatsTests {
    private let bench = Exercise(
        id: 1, name: "Bench Press", muscleGroup: .chest, equipment: .barbell, type: .weightReps, isCustom: false
    )
    private let pullUp = Exercise(
        id: 2, name: "Pull Up", muscleGroup: .back, equipment: .bodyweight, type: .bodyweightReps, isCustom: false
    )
    private let plank = Exercise(
        id: 3, name: "Plank", muscleGroup: .core, equipment: .bodyweight, type: .duration, isCustom: false
    )

    private func workout(_ exercises: [(Exercise, [WorkoutSet])]) -> Workout {
        Workout(
            id: 1,
            startedAt: Date(timeIntervalSince1970: 0),
            exercises: exercises.enumerated().map { index, pair in
                WorkoutExercise(id: Int64(index + 1), exercise: pair.0, position: index, sets: pair.1)
            }
        )
    }

    @Test func volumeSumsWeightTimesRepsOfCompletedSetsAcrossExercises() {
        let workout = workout([
            (
                bench,
                [
                    WorkoutSet(position: 0, weightKg: 60, reps: 10, completed: true),
                    WorkoutSet(position: 1, weightKg: 70, reps: 5, completed: true),
                ]
            ),
            (bench, [WorkoutSet(position: 0, weightKg: 20, reps: 3, completed: true)]),
        ])

        #expect(workout.totalVolumeKg == 600 + 350 + 60)
    }

    @Test func volumeIgnoresIncompleteSets() {
        let workout = workout([
            (
                bench,
                [
                    WorkoutSet(position: 0, weightKg: 60, reps: 10, completed: true),
                    WorkoutSet(position: 1, weightKg: 100, reps: 10, completed: false),
                ]
            )
        ])

        #expect(workout.totalVolumeKg == 600)
    }

    @Test func volumeIgnoresCompletedSetsWithMissingWeightOrReps() {
        let workout = workout([
            (
                bench,
                [
                    WorkoutSet(position: 0, weightKg: nil, reps: 10, completed: true),
                    WorkoutSet(position: 1, weightKg: 60, reps: nil, completed: true),
                    WorkoutSet(position: 2, completed: true),
                ]
            )
        ])

        #expect(workout.totalVolumeKg == 0)
    }

    @Test func bodyweightVolumeCountsOnlyAddedWeight() {
        let workout = workout([
            (
                pullUp,
                [
                    WorkoutSet(position: 0, weightKg: 10, reps: 8, completed: true),
                    WorkoutSet(position: 1, weightKg: nil, reps: 12, completed: true),
                ]
            )
        ])

        #expect(workout.totalVolumeKg == 80)
    }

    @Test func durationExercisesCountZeroEvenWithValues() {
        let workout = workout([
            (
                plank,
                [
                    WorkoutSet(position: 0, durationSec: 60, completed: true),
                    WorkoutSet(position: 1, weightKg: 20, reps: 1, durationSec: 30, completed: true),
                ]
            )
        ])

        #expect(workout.totalVolumeKg == 0)
    }

    @Test func volumeKeepsDecimalWeights() {
        let workout = workout([
            (
                bench,
                [
                    WorkoutSet(position: 0, weightKg: 62.5, reps: 3, completed: true),
                    WorkoutSet(position: 1, weightKg: 1.25, reps: 4, completed: true),
                ]
            )
        ])

        #expect(abs(workout.totalVolumeKg - 192.5) < 1e-9)
    }

    @Test func emptyWorkoutHasZeroVolume() {
        #expect(workout([]).totalVolumeKg == 0)
    }

    @Test func durationIsFinishedMinusStarted() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let workout = Workout(startedAt: start, finishedAt: start.addingTimeInterval(3_725.5))

        #expect(workout.duration == 3_725.5)
    }

    @Test func durationIsNilWhileInProgress() {
        #expect(Workout(startedAt: Date(timeIntervalSince1970: 0)).duration == nil)
    }
}
