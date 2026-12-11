import Domain
import Foundation

/// `WorkoutRepository`'nin bellek içi fake'i; sözleşme protokolün doc-comment'indedir. Egzersizleri çözümlemek
/// için `FakeExerciseRepository` ile aynı `InMemoryStore`'u almalıdır. Sağlık senkron kuyruğu da bu store'dadır;
/// kuyruğa ekleme version'ı `clock` ile hesaplanır.
public final class FakeWorkoutRepository: WorkoutRepository {
    private let store: InMemoryStore
    private let clock: AppClock

    public init(store: InMemoryStore, clock: AppClock = .system) {
        self.store = store
        self.clock = clock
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

    public func createWorkoutFromRoutine(routineId: Int64, startedAt: Date) async throws -> Int64? {
        try store.write { tables in
            guard let routine = tables.routines.row(routineId) else { return nil }
            let routineExercises = tables.routineExercises.rows
                .filter { $0.routineId == routineId }
                .sorted { ($0.position, $0.id) < ($1.position, $1.id) }
            let workoutId = tables.workouts.insert {
                WorkoutRow(id: $0, startedAt: startedAt.roundedToMillisecond, name: routine.name)
            }
            for (position, routineExercise) in routineExercises.enumerated() {
                let workoutExerciseId = tables.workoutExercises.insert {
                    WorkoutExerciseRow(
                        id: $0,
                        workoutId: workoutId,
                        exerciseId: routineExercise.exerciseId,
                        position: position,
                        targetReps: routineExercise.targetReps,
                        restSec: routineExercise.restSec
                    )
                }
                for setPosition in stride(from: 0, to: routineExercise.targetSets, by: 1) {
                    _ = tables.sets.insert { id in
                        SetRow(
                            workoutExerciseId: workoutExerciseId, workoutSet: WorkoutSet(id: id, position: setPosition)
                        )
                    }
                }
            }
            return workoutId
        }
    }

    public func finishWorkout(id: Int64, finishedAt: Date) async throws {
        let now = clock.now()
        try store.write { tables in
            guard tables.workouts.row(id) != nil else { return }
            tables.workouts.update(id) { $0.finishedAt = finishedAt.roundedToMillisecond }
            tables.enqueueHealthSync(workoutId: id, now: now)
        }
    }

    public func observePreviousSets(exerciseIds: Set<Int64>)
        -> any AsyncSequence<[Int64: [WorkoutSet]], any Error> & Sendable
    {
        store.observe { tables in
            let finished = tables.workouts.rows
                .filter { $0.finishedAt != nil }
                .sorted { ($0.startedAt, $0.id) > ($1.startedAt, $1.id) }
            var result: [Int64: [WorkoutSet]] = [:]
            for exerciseId in exerciseIds {
                for workout in finished {
                    let sets = tables.workoutExercises.rows
                        .filter { $0.workoutId == workout.id && $0.exerciseId == exerciseId }
                        .sorted { ($0.position, $0.id) < ($1.position, $1.id) }
                        .flatMap { tables.sets(of: $0.id).filter(\.completed) }
                    if !sets.isEmpty {
                        result[exerciseId] = sets
                        break
                    }
                }
            }
            return result
        }
    }

    public func finishWorkoutKeepingCompletedSets(id: Int64, finishedAt: Date) async throws -> FinishWorkoutResult {
        let now = clock.now()
        return try store.write { tables in
            guard tables.workouts.row(id) != nil else { return .notFound }
            let exerciseIds = Set(tables.workoutExercises.rows.filter { $0.workoutId == id }.map(\.id))
            let keptExerciseIds = Set(
                tables.sets.rows
                    .filter { exerciseIds.contains($0.workoutExerciseId) && $0.workoutSet.completed }
                    .map(\.workoutExerciseId)
            )
            guard !keptExerciseIds.isEmpty else { return .noCompletedSets }
            tables.sets.removeAll { exerciseIds.contains($0.workoutExerciseId) && !$0.workoutSet.completed }
            tables.workoutExercises.removeAll { exerciseIds.contains($0.id) && !keptExerciseIds.contains($0.id) }
            tables.workouts.update(id) { $0.finishedAt = finishedAt.roundedToMillisecond }
            tables.enqueueHealthSync(workoutId: id, now: now)
            return .finished
        }
    }

    public func deleteWorkout(id: Int64) async throws {
        let now = clock.now()
        try store.write { tables in
            let wasFinished = tables.workouts.row(id)?.finishedAt != nil
            let exerciseIds = Set(tables.workoutExercises.rows.filter { $0.workoutId == id }.map(\.id))
            tables.sets.removeAll { exerciseIds.contains($0.workoutExerciseId) }
            tables.workoutExercises.removeAll { $0.workoutId == id }
            tables.workouts.removeAll { $0.id == id }
            if wasFinished {
                tables.enqueueHealthSync(workoutId: id, now: now)
            }
        }
    }

    public func addExercise(workoutId: Int64, exerciseId: Int64, targetReps: Int?, restSec: Int?) async throws
        -> Int64
    {
        try store.write { tables in
            guard tables.workouts.row(workoutId) != nil, tables.exercises.row(exerciseId) != nil else {
                throw NotFoundError()
            }
            return tables.appendExercise(
                workoutId: workoutId, exerciseId: exerciseId, targetReps: targetReps, restSec: restSec
            )
        }
    }

    public func addExercises(workoutId: Int64, exerciseIds: [Int64]) async throws {
        try store.write { tables in
            guard
                exerciseIds.isEmpty
                    || (tables.workouts.row(workoutId) != nil
                        && exerciseIds.allSatisfy({ tables.exercises.row($0) != nil }))
            else { throw NotFoundError() }
            for exerciseId in exerciseIds {
                let workoutExerciseId = tables.appendExercise(
                    workoutId: workoutId, exerciseId: exerciseId, targetReps: nil, restSec: nil
                )
                _ = tables.sets.insert { id in
                    SetRow(workoutExerciseId: workoutExerciseId, workoutSet: WorkoutSet(id: id, position: 0))
                }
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

// Geçmiş (spec §7) metotları ayrı extension'da: sınıf gövdesi `type_body_length` sınırını aşmasın.
extension FakeWorkoutRepository {
    public func observeFinishedWorkouts(in interval: DateInterval)
        -> any AsyncSequence<[Workout], any Error> & Sendable
    {
        let start = interval.start.roundedToMillisecond
        let end = interval.end.roundedToMillisecond
        return store.observe { tables in
            tables.workouts.rows
                .filter { $0.finishedAt != nil && $0.startedAt >= start && $0.startedAt < end }
                .sorted { ($0.startedAt, $0.id) > ($1.startedAt, $1.id) }
                .map(tables.workout)
        }
    }

    public func restoreWorkout(_ workout: Workout) async throws {
        let now = clock.now()
        try store.write { tables in
            let setIds = workout.exercises.flatMap { $0.sets.map(\.id) }
            guard tables.workouts.row(workout.id) == nil,
                workout.exercises.allSatisfy({ tables.workoutExercises.row($0.id) == nil }),
                setIds.allSatisfy({ tables.sets.row($0) == nil })
            else { throw DuplicateIdError() }
            guard workout.exercises.allSatisfy({ tables.exercises.row($0.exercise.id) != nil }) else {
                throw NotFoundError()
            }
            tables.workouts.insert(
                restoring: WorkoutRow(
                    id: workout.id,
                    startedAt: workout.startedAt.roundedToMillisecond,
                    finishedAt: workout.finishedAt?.roundedToMillisecond,
                    name: workout.name,
                    note: workout.note
                )
            )
            for item in workout.exercises {
                tables.workoutExercises.insert(
                    restoring: WorkoutExerciseRow(
                        id: item.id,
                        workoutId: workout.id,
                        exerciseId: item.exercise.id,
                        position: item.position,
                        targetReps: item.targetReps,
                        restSec: item.restSec
                    )
                )
                for set in item.sets {
                    tables.sets.insert(restoring: SetRow(workoutExerciseId: item.id, workoutSet: set))
                }
            }
            if workout.finishedAt != nil {
                tables.enqueueHealthSync(workoutId: workout.id, now: now)
            }
        }
    }

    public func saveEditedWorkout(_ workout: Workout) async throws {
        let now = clock.now()
        try store.write { tables in
            guard tables.workouts.row(workout.id) != nil else { return }
            let existingIds = Set(tables.workoutExercises.rows.filter { $0.workoutId == workout.id }.map(\.id))
            let keptIds = Set(workout.exercises.map(\.id))
            guard keptIds.isSubset(of: existingIds) else { throw NotFoundError() }

            tables.workouts.update(workout.id) { row in
                row.name = workout.name
                row.note = workout.note
            }
            let removedIds = existingIds.subtracting(keptIds)
            tables.sets.removeAll { removedIds.contains($0.workoutExerciseId) }
            tables.workoutExercises.removeAll { removedIds.contains($0.id) }
            for item in workout.exercises {
                tables.workoutExercises.update(item.id) { $0.position = item.position }
                let keptSetIds = Set(item.sets.map(\.id).filter { $0 != 0 })
                tables.sets.removeAll { $0.workoutExerciseId == item.id && !keptSetIds.contains($0.id) }
                for set in item.sets {
                    if set.id == 0 {
                        _ = tables.sets.insert { id in
                            var row = set
                            row.id = id
                            return SetRow(workoutExerciseId: item.id, workoutSet: row)
                        }
                    } else if tables.sets.row(set.id)?.workoutExerciseId == item.id {
                        // Başka antrenman egzersizine ait set güncellenmez (GRDB'deki `workout_exercise_id` filtresi).
                        tables.sets.update(set.id) { $0.workoutSet = set }
                    }
                }
            }
            tables.enqueueHealthSync(workoutId: workout.id, now: now)
        }
    }
}

extension Tables {
    /// Antrenman egzersizini antrenmanın sonuna (`max + 1`) ekler ve id'sini döndürür.
    fileprivate mutating func appendExercise(workoutId: Int64, exerciseId: Int64, targetReps: Int?, restSec: Int?)
        -> Int64
    {
        let siblings = workoutExercises.rows.filter { $0.workoutId == workoutId }
        let position = (siblings.map(\.position).max() ?? -1) + 1
        return workoutExercises.insert {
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

    /// Antrenman egzersizinin setleri, `position` artan, eşitlikte `id` artan.
    fileprivate func sets(of workoutExerciseId: Int64) -> [WorkoutSet] {
        sets.rows
            .filter { $0.workoutExerciseId == workoutExerciseId }
            .map(\.workoutSet)
            .sorted { ($0.position, $0.id) < ($1.position, $1.id) }
    }

    fileprivate func workout(_ row: WorkoutRow) -> Workout {
        let exercises = workoutExercises.rows
            .filter { $0.workoutId == row.id }
            .sorted { ($0.position, $0.id) < ($1.position, $1.id) }
            .compactMap { row -> WorkoutExercise? in
                guard let exercise = self.exercises.row(row.exerciseId) else { return nil }
                return WorkoutExercise(
                    id: row.id,
                    exercise: exercise,
                    position: row.position,
                    targetReps: row.targetReps,
                    restSec: row.restSec,
                    sets: sets(of: row.id)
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
