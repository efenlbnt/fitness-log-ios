import Domain
import Foundation
import GRDB
import Testing

@testable import DataLayer

/// Yalnızca GRDB'ye özgü şema davranışları: yabancı anahtarlar (RESTRICT/CASCADE) ve zamanın milisaniye
/// olarak saklanması. Repository sözleşmesi `*RepositoryContractTests`'tedir.
struct GRDBSchemaTests {
    private let writer: any DatabaseWriter
    private let exercises: GRDBExerciseRepository
    private let workouts: GRDBWorkoutRepository
    private let routines: GRDBRoutineRepository

    init() throws {
        writer = try makeEmptyGRDBDatabase()
        exercises = GRDBExerciseRepository(writer: writer)
        workouts = GRDBWorkoutRepository(writer: writer, clock: .system)
        routines = GRDBRoutineRepository(writer: writer)
    }

    @Test func deletingExerciseUsedInWorkoutIsRestricted() async throws {
        let bench = try await insertExercise("bench", into: exercises)
        let workoutId = try await workouts.createWorkout(startedAt: TestDates.early, name: nil)
        _ = try await workouts.addExercise(workoutId: workoutId, exerciseId: bench.id, targetReps: nil, restSec: nil)

        #expect(throws: DatabaseError.self) {
            try writer.write { db in
                try db.execute(sql: "DELETE FROM exercise WHERE id = ?", arguments: [bench.id])
            }
        }
        #expect(try count("exercise") == 1)
    }

    @Test func deletingExerciseUsedInRoutineIsRestricted() async throws {
        let bench = try await insertExercise("bench", into: exercises)
        _ = try await routines.saveRoutine(
            Routine(name: "Push", exercises: [RoutineExercise(exercise: bench, position: 0, targetSets: 3)]))

        #expect(throws: DatabaseError.self) {
            try writer.write { db in
                try db.execute(sql: "DELETE FROM exercise WHERE id = ?", arguments: [bench.id])
            }
        }
        #expect(try count("exercise") == 1)
    }

    @Test func deletingWorkoutCascadesToExercisesAndSets() async throws {
        let bench = try await insertExercise("bench", into: exercises)
        let workoutId = try await workouts.createWorkout(startedAt: TestDates.early, name: nil)
        let workoutExerciseId = try await workouts.addExercise(
            workoutId: workoutId, exerciseId: bench.id, targetReps: nil, restSec: nil)
        _ = try await workouts.addSet(workoutExerciseId: workoutExerciseId, set: WorkoutSet(position: 0, reps: 5))

        try await writer.write { db in
            try db.execute(sql: "DELETE FROM workout WHERE id = ?", arguments: [workoutId])
        }

        #expect(try count("workout_exercise") == 0)
        #expect(try count("workout_set") == 0)
        #expect(try count("exercise") == 1)
    }

    @Test func deletingWorkoutExerciseCascadesToSets() async throws {
        let bench = try await insertExercise("bench", into: exercises)
        let workoutId = try await workouts.createWorkout(startedAt: TestDates.early, name: nil)
        let workoutExerciseId = try await workouts.addExercise(
            workoutId: workoutId, exerciseId: bench.id, targetReps: nil, restSec: nil)
        _ = try await workouts.addSet(workoutExerciseId: workoutExerciseId, set: WorkoutSet(position: 0, reps: 5))

        try await writer.write { db in
            try db.execute(sql: "DELETE FROM workout_exercise WHERE id = ?", arguments: [workoutExerciseId])
        }

        #expect(try count("workout_set") == 0)
    }

    @Test func deletingRoutineCascadesToRoutineExercises() async throws {
        let bench = try await insertExercise("bench", into: exercises)
        let routineId = try await routines.saveRoutine(
            Routine(name: "Push", exercises: [RoutineExercise(exercise: bench, position: 0, targetSets: 3)]))

        try await writer.write { db in
            try db.execute(sql: "DELETE FROM routine WHERE id = ?", arguments: [routineId])
        }

        #expect(try count("routine_exercise") == 0)
        #expect(try count("exercise") == 1)
    }

    @Test func datesAreStoredAsEpochMillisecondsWithoutLoss() async throws {
        let startedAt = Date(timeIntervalSince1970: 1_700_000_000.123)
        let finishedAt = Date(timeIntervalSince1970: 1_700_003_600.999)
        let id = try await workouts.createWorkout(startedAt: startedAt, name: nil)
        try await workouts.finishWorkout(id: id, finishedAt: finishedAt)

        let stored = try await writer.read { db in
            [
                try Int64.fetchOne(db, sql: "SELECT started_at FROM workout"),
                try Int64.fetchOne(db, sql: "SELECT finished_at FROM workout"),
            ]
        }
        #expect(stored == [1_700_000_000_123, 1_700_003_600_999])

        let workout = try await currentValue(workouts.observeWorkout(id: id))
        #expect(workout?.startedAt == startedAt)
        #expect(workout?.finishedAt == finishedAt)
    }

    // ms altı en yakın ms'ye yuvarlanır (…123.7 → 124). Kırpma yerine yuvarlama bilerek seçildi:
    // `floor`, tam ms değerlerde kayan nokta hatasıyla bir ms geri kayabilir.
    @Test func subMillisecondPartIsRoundedToNearestMillisecond() async throws {
        let id = try await workouts.createWorkout(startedAt: Date(timeIntervalSince1970: 1_700_000_000.1237), name: nil)

        let stored = try await writer.read { db in
            try Int64.fetchOne(db, sql: "SELECT started_at FROM workout WHERE id = ?", arguments: [id])
        }
        #expect(stored == 1_700_000_000_124)
        let workout = try await currentValue(workouts.observeWorkout(id: id))
        #expect(workout?.startedAt == Date(timeIntervalSince1970: 1_700_000_000.124))
    }

    private func count(_ table: String) throws -> Int {
        try writer.read { db in try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM \(table)") ?? 0 }
    }
}
