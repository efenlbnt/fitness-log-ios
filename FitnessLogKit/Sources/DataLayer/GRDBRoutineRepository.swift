import Domain
import GRDB

/// `RoutineRepository`'nin GRDB implementasyonu. Sözleşme protokolün doc-comment'indedir.
public struct GRDBRoutineRepository: RoutineRepository {
    private let writer: any DatabaseWriter

    public init(writer: any DatabaseWriter) {
        self.writer = writer
    }

    public func observeRoutines() -> any AsyncSequence<[Routine], any Error> & Sendable {
        ValueObservation
            .tracking { db in
                // `name` kolonu NOCASE harmanlamalı tanımlı.
                let records = try RoutineRecord.order(Column("name"), Column("id")).fetchAll(db)
                return try Self.fetchRoutines(db, records: records)
            }
            .removeDuplicates()
            .values(in: writer)
    }

    public func observeRoutine(id: Int64) -> any AsyncSequence<Routine?, any Error> & Sendable {
        ValueObservation
            .tracking { db in
                let record = try RoutineRecord.fetchOne(db, key: id)
                return try Self.fetchRoutines(db, records: record.map { [$0] } ?? []).first
            }
            .removeDuplicates()
            .values(in: writer)
    }

    public func saveRoutine(_ routine: Routine) async throws -> Int64 {
        try await writer.write { db in
            var record: RoutineRecord
            if routine.id == 0 {
                record = RoutineRecord(id: nil, name: routine.name)
                try record.insert(db)
            } else {
                // Olmayan rutinde `RecordError.recordNotFound` fırlatır; transaction geri alınır.
                record = try RoutineRecord.find(db, key: routine.id)
                record.name = routine.name
                try record.update(db)
                _ = try RoutineExerciseRecord.filter(Column("routine_id") == routine.id).deleteAll(db)
            }
            let routineId = record.id ?? 0
            for routineExercise in routine.exercises {
                // Olmayan egzersiz yabancı anahtar ihlaliyle hata fırlatır; transaction geri alınır.
                var child = RoutineExerciseRecord(routineExercise, routineId: routineId)
                try child.insert(db)
            }
            return routineId
        }
    }

    public func deleteRoutine(id: Int64) async throws {
        try await writer.write { db in
            _ = try RoutineRecord.deleteOne(db, key: id)
        }
    }

    /// Rutin kayıtlarını egzersizleriyle tek okuma içinde birleştirir (rutin sayısından bağımsız olarak üç
    /// sorgu). Kayıtların sırası korunur.
    private static func fetchRoutines(_ db: Database, records: [RoutineRecord]) throws -> [Routine] {
        let routineExercises =
            try RoutineExerciseRecord
            .filter(records.compactMap(\.id).contains(Column("routine_id")))
            .order(Column("position"), Column("id"))
            .fetchAll(db)
        let exercises = try ExerciseRecord.fetchDomainById(db, ids: routineExercises.map(\.exerciseId))
        let exercisesByRoutine = Dictionary(grouping: routineExercises, by: \.routineId)

        return try records.map { routine in
            let children = try (exercisesByRoutine[routine.id ?? 0] ?? []).map { routineExercise in
                routineExercise.toDomain(exercise: try ExerciseRecord.lookup(routineExercise.exerciseId, in: exercises))
            }
            return routine.toDomain(exercises: children)
        }
    }
}
