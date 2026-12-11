import Domain
import Foundation
import GRDB

/// `WorkoutRepository`'nin GRDB implementasyonu. Sözleşme protokolün doc-comment'indedir.
///
/// Ekleme metotlarında olmayan ebeveyn veya egzersiz, yabancı anahtar ihlaliyle hata fırlatır ve transaction
/// geri alınır. Sağlık senkron kuyruğuna ekleme `HealthSyncQueue` ile, `clock`'un o anki zamanıyla yapılır.
public struct GRDBWorkoutRepository: WorkoutRepository {
    // `internal`: geçmiş metotları ayrı dosyadaki extension'da (`GRDBWorkoutRepository+History.swift`).
    let writer: any DatabaseWriter
    let clock: AppClock

    public init(writer: any DatabaseWriter, clock: AppClock) {
        self.writer = writer
        self.clock = clock
    }

    public func observeActiveWorkout() -> any AsyncSequence<Workout?, any Error> & Sendable {
        ValueObservation
            .tracking { db in
                let record =
                    try WorkoutRecord
                    .filter(Column("finished_at") == nil)
                    .order(Column("started_at").desc, Column("id").desc)
                    .fetchOne(db)
                return try Self.fetchWorkouts(db, records: record.map { [$0] } ?? []).first
            }
            .removeDuplicates()
            .values(in: writer)
    }

    public func observeFinishedWorkouts() -> any AsyncSequence<[Workout], any Error> & Sendable {
        ValueObservation
            .tracking { db in
                let records =
                    try WorkoutRecord
                    .filter(Column("finished_at") != nil)
                    .order(Column("started_at").desc, Column("id").desc)
                    .fetchAll(db)
                return try Self.fetchWorkouts(db, records: records)
            }
            .removeDuplicates()
            .values(in: writer)
    }

    public func observeWorkout(id: Int64) -> any AsyncSequence<Workout?, any Error> & Sendable {
        ValueObservation
            .tracking { db in
                let record = try WorkoutRecord.fetchOne(db, key: id)
                return try Self.fetchWorkouts(db, records: record.map { [$0] } ?? []).first
            }
            .removeDuplicates()
            .values(in: writer)
    }

    public func createWorkout(startedAt: Date, name: String?) async throws -> Int64 {
        try await writer.write { db in
            var record = WorkoutRecord(startedAt: startedAt, name: name)
            try record.insert(db)
            return record.id ?? 0
        }
    }

    public func finishWorkout(id: Int64, finishedAt: Date) async throws {
        let now = clock.now()
        try await writer.write { db in
            let updated =
                try WorkoutRecord
                .filter(key: id)
                .updateAll(db, Column("finished_at").set(to: finishedAt.epochMillis))
            if updated > 0 {
                try HealthSyncQueue.enqueue(db, workoutId: id, now: now)
            }
        }
    }

    /// Kaynak antrenman egzersiz başına bir kez seçilir (`ROW_NUMBER`; aday satırlar `exercise_id` index'iyle
    /// bulunur), sonra o antrenmandaki o egzersizin tamamlanmış setleri tek sorguda okunur.
    public func observePreviousSets(exerciseIds: Set<Int64>)
        -> any AsyncSequence<[Int64: [WorkoutSet]], any Error> & Sendable
    {
        ValueObservation
            .tracking { db -> [Int64: [WorkoutSet]] in
                guard !exerciseIds.isEmpty else { return [:] }
                let request: SQLRequest<Row> = """
                    WITH source AS (
                        SELECT we.exercise_id, we.workout_id, ROW_NUMBER() OVER (
                            PARTITION BY we.exercise_id ORDER BY w.started_at DESC, w.id DESC
                        ) AS recency
                        FROM workout_exercise AS we
                        JOIN workout AS w ON w.id = we.workout_id
                        WHERE we.exercise_id IN \(exerciseIds) AND w.finished_at IS NOT NULL
                            AND EXISTS (
                                SELECT 1 FROM workout_set AS s
                                WHERE s.workout_exercise_id = we.id AND s.completed = 1
                            )
                    )
                    SELECT ws.*, we.exercise_id AS source_exercise_id
                    FROM source
                    JOIN workout_exercise AS we
                        ON we.workout_id = source.workout_id AND we.exercise_id = source.exercise_id
                    JOIN workout_set AS ws ON ws.workout_exercise_id = we.id AND ws.completed = 1
                    WHERE source.recency = 1
                    ORDER BY we.position, we.id, ws.position, ws.id
                    """
                var result: [Int64: [WorkoutSet]] = [:]
                for row in try request.fetchAll(db) {
                    let exerciseId: Int64 = row["source_exercise_id"]
                    result[exerciseId, default: []].append(try WorkoutSetRecord(row: row).toDomain())
                }
                return result
            }
            .removeDuplicates()
            .values(in: writer)
    }

    public func finishWorkoutKeepingCompletedSets(id: Int64, finishedAt: Date) async throws -> FinishWorkoutResult {
        let now = clock.now()
        return try await writer.write { db in
            guard try WorkoutRecord.exists(db, key: id) else { return .notFound }
            let hasCompletedSet = try Bool.fetchOne(
                db,
                sql: """
                    SELECT EXISTS (
                        SELECT 1 FROM workout_set AS s
                        JOIN workout_exercise AS we ON we.id = s.workout_exercise_id
                        WHERE we.workout_id = ? AND s.completed = 1
                    )
                    """,
                arguments: [id]
            )
            guard hasCompletedSet == true else { return .noCompletedSets }
            try db.execute(
                sql: """
                    DELETE FROM workout_set
                    WHERE completed = 0
                        AND workout_exercise_id IN (SELECT id FROM workout_exercise WHERE workout_id = ?)
                    """,
                arguments: [id]
            )
            // Kalan setlerin hepsi tamamlanmış: seti kalmayan egzersizin tamamlanmış seti yoktu.
            try db.execute(
                sql: """
                    DELETE FROM workout_exercise
                    WHERE workout_id = ?
                        AND NOT EXISTS (SELECT 1 FROM workout_set WHERE workout_exercise_id = workout_exercise.id)
                    """,
                arguments: [id]
            )
            _ =
                try WorkoutRecord
                .filter(key: id)
                .updateAll(db, Column("finished_at").set(to: finishedAt.epochMillis))
            try HealthSyncQueue.enqueue(db, workoutId: id, now: now)
            return .finished
        }
    }

    public func addExercise(
        workoutId: Int64,
        exerciseId: Int64,
        targetReps: Int?,
        restSec: Int?
    ) async throws -> Int64 {
        try await writer.write { db in
            try Self.appendExercise(
                db, workoutId: workoutId, exerciseId: exerciseId, targetReps: targetReps, restSec: restSec
            )
        }
    }

    public func addExercises(workoutId: Int64, exerciseIds: [Int64]) async throws {
        try await writer.write { db in
            for exerciseId in exerciseIds {
                let workoutExerciseId = try Self.appendExercise(
                    db, workoutId: workoutId, exerciseId: exerciseId, targetReps: nil, restSec: nil
                )
                var set = WorkoutSetRecord(WorkoutSet(position: 0), workoutExerciseId: workoutExerciseId, position: 0)
                try set.insert(db)
            }
        }
    }

    public func removeExercise(workoutExerciseId: Int64) async throws {
        try await writer.write { db in
            _ = try WorkoutExerciseRecord.deleteOne(db, key: workoutExerciseId)
        }
    }

    public func addSet(workoutExerciseId: Int64, set: WorkoutSet) async throws -> Int64 {
        try await writer.write { db in
            let maxPosition = try Int.fetchOne(
                db,
                sql: "SELECT MAX(position) FROM workout_set WHERE workout_exercise_id = ?",
                arguments: [workoutExerciseId]
            )
            var record = WorkoutSetRecord(
                set,
                workoutExerciseId: workoutExerciseId,
                position: (maxPosition ?? -1) + 1
            )
            try record.insert(db)
            return record.id ?? 0
        }
    }

    public func updateSet(_ set: WorkoutSet) async throws {
        try await writer.write { db in
            _ =
                try WorkoutSetRecord
                .filter(key: set.id)
                .updateAll(
                    db,
                    Column("weight_kg").set(to: set.weightKg),
                    Column("reps").set(to: set.reps),
                    Column("duration_sec").set(to: set.durationSec),
                    Column("rpe").set(to: set.rpe),
                    Column("completed").set(to: set.completed)
                )
        }
    }

    public func deleteSet(id: Int64) async throws {
        try await writer.write { db in
            _ = try WorkoutSetRecord.deleteOne(db, key: id)
        }
    }

    /// Antrenman egzersizini antrenmanın sonuna (`max + 1`) ekler ve id'sini döndürür.
    private static func appendExercise(
        _ db: Database,
        workoutId: Int64,
        exerciseId: Int64,
        targetReps: Int?,
        restSec: Int?
    ) throws -> Int64 {
        let maxPosition = try Int.fetchOne(
            db,
            sql: "SELECT MAX(position) FROM workout_exercise WHERE workout_id = ?",
            arguments: [workoutId]
        )
        var record = WorkoutExerciseRecord(
            id: nil,
            workoutId: workoutId,
            exerciseId: exerciseId,
            position: (maxPosition ?? -1) + 1,
            targetReps: targetReps,
            restSec: restSec
        )
        try record.insert(db)
        return record.id ?? 0
    }

    /// Antrenman kayıtlarını egzersizleri ve setleriyle tek okuma içinde birleştirir (antrenman sayısından
    /// bağımsız olarak dört sorgu). Kayıtların sırası korunur.
    static func fetchWorkouts(_ db: Database, records: [WorkoutRecord]) throws -> [Workout] {
        let workoutExercises =
            try WorkoutExerciseRecord
            .filter(records.compactMap(\.id).contains(Column("workout_id")))
            .order(Column("position"), Column("id"))
            .fetchAll(db)
        let exercises = try ExerciseRecord.fetchDomainById(db, ids: workoutExercises.map(\.exerciseId))
        let sets =
            try WorkoutSetRecord
            .filter(workoutExercises.compactMap(\.id).contains(Column("workout_exercise_id")))
            .order(Column("position"), Column("id"))
            .fetchAll(db)
        let setsByParent = Dictionary(grouping: sets, by: \.workoutExerciseId)
        let exercisesByWorkout = Dictionary(grouping: workoutExercises, by: \.workoutId)

        return try records.map { workout in
            let children = try (exercisesByWorkout[workout.id ?? 0] ?? []).map { workoutExercise in
                workoutExercise.toDomain(
                    exercise: try ExerciseRecord.lookup(workoutExercise.exerciseId, in: exercises),
                    sets: (setsByParent[workoutExercise.id ?? 0] ?? []).map { $0.toDomain() }
                )
            }
            return workout.toDomain(exercises: children)
        }
    }
}

// Rutinden başlatma ayrı extension'da: struct gövdesi `type_body_length` sınırını aşmasın.
extension GRDBWorkoutRepository {
    public func createWorkoutFromRoutine(routineId: Int64, startedAt: Date) async throws -> Int64? {
        try await writer.write { db in
            guard let routine = try RoutineRecord.fetchOne(db, key: routineId) else { return nil }
            let routineExercises =
                try RoutineExerciseRecord
                .filter(Column("routine_id") == routineId)
                .order(Column("position"), Column("id"))
                .fetchAll(db)
            var workout = WorkoutRecord(startedAt: startedAt, name: routine.name)
            try workout.insert(db)
            let workoutId = workout.id ?? 0
            for (position, routineExercise) in routineExercises.enumerated() {
                var workoutExercise = WorkoutExerciseRecord(
                    id: nil,
                    workoutId: workoutId,
                    exerciseId: routineExercise.exerciseId,
                    position: position,
                    targetReps: routineExercise.targetReps,
                    restSec: routineExercise.restSec
                )
                try workoutExercise.insert(db)
                // `target_sets` kolonunda CHECK yok; `stride` ≤ 0 değerde boş kalır (`0..<n` tuzağa düşerdi).
                for setPosition in stride(from: 0, to: routineExercise.targetSets, by: 1) {
                    var set = WorkoutSetRecord(
                        WorkoutSet(position: setPosition),
                        workoutExerciseId: workoutExercise.id ?? 0,
                        position: setPosition
                    )
                    try set.insert(db)
                }
            }
            return workoutId
        }
    }
}
