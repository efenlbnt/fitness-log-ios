import Domain
import Foundation
import GRDB

/// `saveEditedWorkout`'a antrenmanın kendi antrenman egzersizi olmayan bir id geldi.
struct ForeignWorkoutExerciseError: Error {}

// Geçmiş (spec §7) metotları ayrı dosyada: struct gövdesi `type_body_length`, dosya `file_length` sınırını
// aşmasın. Sözleşme protokolün doc-comment'indedir.
extension GRDBWorkoutRepository {
    /// Aralık sınırları da saklanan zamanlar gibi milisaniyeye yuvarlanır; sorgu `started_at` index'ini (v3)
    /// kullanır.
    public func observeFinishedWorkouts(in interval: DateInterval)
        -> any AsyncSequence<[Workout], any Error> & Sendable
    {
        let start = interval.start.epochMillis
        let end = interval.end.epochMillis
        return
            ValueObservation
            .tracking { db in
                let records =
                    try WorkoutRecord
                    .filter(Column("finished_at") != nil)
                    .filter(Column("started_at") >= start && Column("started_at") < end)
                    .order(Column("started_at").desc, Column("id").desc)
                    .fetchAll(db)
                return try Self.fetchWorkouts(db, records: records)
            }
            .removeDuplicates()
            .values(in: writer)
    }

    /// Geçmişteki sil / "Geri al" çiftinin yanında. Yalnızca bitmiş antrenmanın silinmesi kuyruğa girer; devam
    /// edenin silinmesi (iptal) girmez.
    public func deleteWorkout(id: Int64) async throws {
        let now = clock.now()
        try await writer.write { db in
            let wasFinished = try WorkoutRecord.fetchOne(db, key: id)?.finishedAt != nil
            _ = try WorkoutRecord.deleteOne(db, key: id)
            if wasFinished {
                try HealthSyncQueue.enqueue(db, workoutId: id, now: now)
            }
        }
    }

    /// Var olan id'ye ekleme `UNIQUE`, olmayan egzersiz yabancı anahtar ihlaliyle hata fırlatır; transaction geri
    /// alınır.
    public func restoreWorkout(_ workout: Workout) async throws {
        let now = clock.now()
        try await writer.write { db in
            var workoutRecord = WorkoutRecord(
                id: workout.id,
                startedAt: workout.startedAt.epochMillis,
                finishedAt: workout.finishedAt?.epochMillis,
                name: workout.name,
                note: workout.note
            )
            try workoutRecord.insert(db)
            for item in workout.exercises {
                var exerciseRecord = WorkoutExerciseRecord(
                    id: item.id,
                    workoutId: workout.id,
                    exerciseId: item.exercise.id,
                    position: item.position,
                    targetReps: item.targetReps,
                    restSec: item.restSec
                )
                try exerciseRecord.insert(db)
                for set in item.sets {
                    var setRecord = WorkoutSetRecord(set, workoutExerciseId: item.id, position: set.position)
                    setRecord.id = set.id
                    try setRecord.insert(db)
                }
            }
            if workout.finishedAt != nil {
                try HealthSyncQueue.enqueue(db, workoutId: workout.id, now: now)
            }
        }
    }

    public func saveEditedWorkout(_ workout: Workout) async throws {
        let now = clock.now()
        try await writer.write { db in
            guard try WorkoutRecord.exists(db, key: workout.id) else { return }
            let existingIds = try Int64.fetchSet(
                db,
                sql: "SELECT id FROM workout_exercise WHERE workout_id = ?",
                arguments: [workout.id]
            )
            let keptIds = workout.exercises.map(\.id)
            guard Set(keptIds).isSubset(of: existingIds) else { throw ForeignWorkoutExerciseError() }

            _ =
                try WorkoutRecord
                .filter(key: workout.id)
                .updateAll(db, Column("name").set(to: workout.name), Column("note").set(to: workout.note))
            // Setler CASCADE ile silinir.
            _ =
                try WorkoutExerciseRecord
                .filter(Column("workout_id") == workout.id && !keptIds.contains(Column("id")))
                .deleteAll(db)
            for item in workout.exercises {
                _ =
                    try WorkoutExerciseRecord
                    .filter(key: item.id)
                    .updateAll(db, Column("position").set(to: item.position))
                try Self.syncSets(db, of: item)
            }
            try HealthSyncQueue.enqueue(db, workoutId: workout.id, now: now)
        }
    }

    /// Antrenman egzersizinin setlerini `item.sets` ile eşitler. Başka bir antrenman egzersizine ait set id'si
    /// güncellenmez (`workout_exercise_id` filtresi).
    private static func syncSets(_ db: Database, of item: WorkoutExercise) throws {
        let keptSetIds = item.sets.map(\.id).filter { $0 != 0 }
        _ =
            try WorkoutSetRecord
            .filter(Column("workout_exercise_id") == item.id && !keptSetIds.contains(Column("id")))
            .deleteAll(db)
        for set in item.sets {
            if set.id == 0 {
                var record = WorkoutSetRecord(set, workoutExerciseId: item.id, position: set.position)
                try record.insert(db)
            } else {
                _ =
                    try WorkoutSetRecord
                    .filter(key: set.id)
                    .filter(Column("workout_exercise_id") == item.id)
                    .updateAll(
                        db,
                        Column("position").set(to: set.position),
                        Column("weight_kg").set(to: set.weightKg),
                        Column("reps").set(to: set.reps),
                        Column("duration_sec").set(to: set.durationSec),
                        Column("rpe").set(to: set.rpe),
                        Column("completed").set(to: set.completed)
                    )
            }
        }
    }
}
