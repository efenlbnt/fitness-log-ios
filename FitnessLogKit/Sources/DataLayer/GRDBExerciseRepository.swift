import Domain
import GRDB

/// `ExerciseRepository`'nin GRDB implementasyonu. Sözleşme protokolün doc-comment'indedir.
public struct GRDBExerciseRepository: ExerciseRepository {
    private let writer: any DatabaseWriter

    public init(writer: any DatabaseWriter) {
        self.writer = writer
    }

    public func observeExercises() -> any AsyncSequence<[Exercise], any Error> & Sendable {
        ValueObservation
            .tracking { db in
                // `name` kolonu NOCASE harmanlamalı tanımlı.
                try ExerciseRecord
                    .filter(Column("is_archived") == false)
                    .order(Column("name"), Column("id"))
                    .fetchAll(db)
                    .map { try $0.toDomain() }
            }
            .removeDuplicates()
            .values(in: writer)
    }

    public func addExercise(_ exercise: Exercise) async throws -> Int64 {
        try await writer.write { db in
            var record = ExerciseRecord(exercise)
            record.id = nil
            try record.insert(db)
            return record.id ?? 0
        }
    }

    public func updateExercise(_ exercise: Exercise) async throws {
        try await writer.write { db in
            do {
                try ExerciseRecord(exercise).update(db)
            } catch RecordError.recordNotFound {
                // Sözleşme: bulunamayan id no-op.
            }
        }
    }
}

extension ExerciseRecord {
    /// Verilen id'lerdeki egzersizleri (arşivliler dahil) id → domain sözlüğü olarak getirir.
    static func fetchDomainById(_ db: Database, ids: [Int64]) throws -> [Int64: Exercise] {
        let exercises = try ExerciseRecord.filter(keys: Set(ids)).fetchAll(db).map { try $0.toDomain() }
        return Dictionary(uniqueKeysWithValues: exercises.map { ($0.id, $0) })
    }

    /// Yabancı anahtarla referans verilen egzersizi sözlükte bulur; yoksa veri bozuktur.
    static func lookup(_ id: Int64, in exercises: [Int64: Exercise]) throws -> Exercise {
        guard let exercise = exercises[id] else {
            throw CorruptDataError(description: "Referans verilen egzersiz bulunamadı: \(id)")
        }
        return exercise
    }
}
