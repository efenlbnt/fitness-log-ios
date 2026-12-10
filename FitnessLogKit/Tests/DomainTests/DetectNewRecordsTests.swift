import Foundation
import TestSupport
import Testing

@testable import Domain

struct DetectNewRecordsTests {
    private let store = InMemoryStore()
    private var workouts: FakeWorkoutRepository { FakeWorkoutRepository(store: store) }
    private var exercises: FakeExerciseRepository { FakeExerciseRepository(store: store) }

    private func addExercise(_ name: String) async throws -> Int64 {
        try await exercises.addExercise(
            Exercise(name: name, muscleGroup: .chest, equipment: .barbell, type: .weightReps, isCustom: false))
    }

    /// `startedAt`'te başlamış, bitmiş antrenman; her egzersiz kendi setleriyle. Id'si.
    private func addFinishedWorkout(_ startedAt: Date, _ performed: (Int64, [WorkoutSet])...) async throws -> Int64 {
        let workoutId = try await workouts.createWorkout(startedAt: startedAt, name: nil)
        for (exerciseId, sets) in performed {
            let workoutExerciseId = try await workouts.addExercise(
                workoutId: workoutId, exerciseId: exerciseId, targetReps: nil, restSec: nil)
            for set in sets {
                _ = try await workouts.addSet(workoutExerciseId: workoutExerciseId, set: set)
            }
        }
        try await workouts.finishWorkout(id: workoutId, finishedAt: startedAt.addingTimeInterval(3_600))
        return workoutId
    }

    @Test func reportsStrictlyGreaterBestsAgainstEarlierWorkoutsIgnoringTiesAndFirstTimeExercises() async throws {
        let benchId = try await addExercise("Bench Press")
        let squatId = try await addExercise("Squat")
        // Bench: en ağır 100, 1RM ≈ 116.67, hacim 500.
        _ = try await addFinishedWorkout(at("2026-11-02"), (benchId, [lift(100, 5)]))
        let finishedId = try await addFinishedWorkout(
            at("2026-11-04"),
            // En ağır 100 (eşitlik, rekor değil), 1RM 120, hacim 600.
            (benchId, [lift(100, 6)]),
            // İlk kez: rekor değil.
            (squatId, [lift(140, 5)])
        )
        // Sonra başlamış: daha ağır olsa da karşılaştırılmaz.
        _ = try await addFinishedWorkout(at("2026-11-06"), (benchId, [lift(150, 10)]))

        let records = try await DetectNewRecords(repository: workouts)(workoutId: finishedId)

        #expect(records.map(\.type) == [.estimatedOneRepMax, .workoutVolume])
        #expect(records.map(\.exercise.id) == [benchId, benchId])
        #expect(records.map(\.valueKg) == [120, 600])
        #expect(records.map(\.previousKg) == [estimatedOneRepMaxKg(weightKg: 100, reps: 5), 500])
    }

    @Test func unknownWorkoutBreaksNothing() async throws {
        let benchId = try await addExercise("Bench Press")
        _ = try await addFinishedWorkout(at("2026-11-02"), (benchId, [lift(100, 5)]))

        #expect(try await DetectNewRecords(repository: workouts)(workoutId: 99).isEmpty)
    }
}
