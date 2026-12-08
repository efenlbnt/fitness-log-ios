import Domain
import Foundation

/// `WorkoutRepository`'nin bellek içi fake'i; sözleşme protokolün doc-comment'indedir. Egzersizleri çözümlemek
/// için `FakeExerciseRepository` ile aynı `InMemoryStore`'u almalıdır.
public final class FakeWorkoutRepository: WorkoutRepository {
    private let store: InMemoryStore

    public init(store: InMemoryStore) {
        self.store = store
    }

    public func observeActiveWorkout() -> any AsyncSequence<Workout?, any Error> & Sendable {
        store.observe { tables in
            tables.workouts.rows
                .filter { $0.finishedAt == nil }
                .max { ($0.startedAt, $0.id) < ($1.startedAt, $1.id) }
                .map(tables.workout)
        }
    }

    public func observeFinishedWorkouts() -> any AsyncSequence<[Workout], any Error> & Sendable {
        store.observe { tables in
            tables.workouts.rows
                .filter { $0.finishedAt != nil }
                .sorted { ($0.startedAt, $0.id) > ($1.startedAt, $1.id) }
                .map(tables.workout)
        }
    }

    public func observeWorkout(id: Int64) -> any AsyncSequence<Workout?, any Error> & Sendable {
        store.observe { tables in
            tables.workouts.row(id).map(tables.workout)
        }
    }

    public func createWorkout(startedAt: Date, name: String?) async throws -> Int64 {
        try store.write { tables in
            tables.workouts.insert { WorkoutRow(id: $0, startedAt: startedAt.roundedToMillisecond, name: name) }
        }
    }

    public func finishWorkout(id: Int64, finishedAt: Date) async throws {
        try store.write { tables in
            tables.workouts.update(id) { $0.finishedAt = finishedAt.roundedToMillisecond }
        }
    }

    public func deleteWorkout(id: Int64) async throws {
        try store.write { tables in
            let exerciseIds = Set(tables.workoutExercises.rows.filter { $0.workoutId == id }.map(\.id))
            tables.sets.removeAll { exerciseIds.contains($0.workoutExerciseId) }
            tables.workoutExercises.removeAll { $0.workoutId == id }
            tables.workouts.removeAll { $0.id == id }
        }
    }

    public func addExercise(workoutId: Int64, exerciseId: Int64, targetReps: Int?, restSec: Int?) async throws
        -> Int64
    {
        try store.write { tables in
            guard tables.workouts.row(workoutId) != nil, tables.exercises.row(exerciseId) != nil else {
                throw NotFoundError()
            }
            let siblings = tables.workoutExercises.rows.filter { $0.workoutId == workoutId }
            let position = (siblings.map(\.position).max() ?? -1) + 1
            return tables.workoutExercises.insert {
                WorkoutExerciseRow(
                    id: $0,
                    workoutId: workoutId,
                    exerciseId: exerciseId,
                    position: position,
                    targetReps: targetReps,
                    restSec: restSec
                )
            }
        }
    }

    public func removeExercise(workoutExerciseId: Int64) async throws {
        try store.write { tables in
            tables.sets.removeAll { $0.workoutExerciseId == workoutExerciseId }
            tables.workoutExercises.removeAll { $0.id == workoutExerciseId }
        }
    }

    public func addSet(workoutExerciseId: Int64, set: WorkoutSet) async throws -> Int64 {
        try store.write { tables in
            guard tables.workoutExercises.row(workoutExerciseId) != nil else { throw NotFoundError() }
            let siblings = tables.sets.rows.filter { $0.workoutExerciseId == workoutExerciseId }
            let position = (siblings.map(\.workoutSet.position).max() ?? -1) + 1
            return tables.sets.insert { id in
                var row = set
                row.id = id
                row.position = position
                return SetRow(workoutExerciseId: workoutExerciseId, workoutSet: row)
            }
        }
    }

    public func updateSet(_ set: WorkoutSet) async throws {
        try store.write { tables in
            tables.sets.update(set.id) { row in
                row.workoutSet.weightKg = set.weightKg
                row.workoutSet.reps = set.reps
                row.workoutSet.durationSec = set.durationSec
                row.workoutSet.rpe = set.rpe
                row.workoutSet.completed = set.completed
            }
        }
    }

    public func deleteSet(id: Int64) async throws {
        try store.write { tables in
            tables.sets.removeAll { $0.id == id }
        }
    }
}

extension Tables {
    fileprivate func workout(_ row: WorkoutRow) -> Workout {
        let exercises = workoutExercises.rows
            .filter { $0.workoutId == row.id }
            .sorted { ($0.position, $0.id) < ($1.position, $1.id) }
            .compactMap { row -> WorkoutExercise? in
                guard let exercise = self.exercises.row(row.exerciseId) else { return nil }
                let sets = sets.rows
                    .filter { $0.workoutExerciseId == row.id }
                    .map(\.workoutSet)
                    .sorted { ($0.position, $0.id) < ($1.position, $1.id) }
                return WorkoutExercise(
                    id: row.id,
                    exercise: exercise,
                    position: row.position,
                    targetReps: row.targetReps,
                    restSec: row.restSec,
                    sets: sets
                )
            }
        return Workout(
            id: row.id,
            startedAt: row.startedAt,
            finishedAt: row.finishedAt,
            name: row.name,
            note: row.note,
            exercises: exercises
        )
    }
}

extension Date {
    /// GRDB implementasyonu gibi en yakın milisaniyeye yuvarlar (sözleşme: zamanlar ms hassasiyetinde).
    fileprivate var roundedToMillisecond: Date {
        Date(timeIntervalSince1970: (timeIntervalSince1970 * 1000).rounded() / 1000)
    }
}
