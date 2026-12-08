import Domain

/// `ExerciseRepository`'nin bellek içi fake'i; sözleşme protokolün doc-comment'indedir.
public final class FakeExerciseRepository: ExerciseRepository {
    private let store: InMemoryStore

    public init(store: InMemoryStore = InMemoryStore()) {
        self.store = store
    }

    public func observeExercises() -> any AsyncSequence<[Exercise], any Error> & Sendable {
        store.observe { tables in
            tables.exercises.rows
                .filter { !$0.isArchived }
                .sorted { $0.name.nocasePrecedes($1.name, tieBreak: $0.id < $1.id) }
        }
    }

    public func addExercise(_ exercise: Exercise) async throws -> Int64 {
        try store.write { tables in
            tables.exercises.insert { id in
                var row = exercise
                row.id = id
                return row
            }
        }
    }

    public func updateExercise(_ exercise: Exercise) async throws {
        try store.write { tables in
            tables.exercises.update(exercise.id) { $0 = exercise }
        }
    }

    public func deleteOrArchive(id: Int64) async throws -> ExerciseRemoval {
        try store.write { tables in
            let isUsed =
                tables.workoutExercises.rows.contains { $0.exerciseId == id }
                || tables.routineExercises.rows.contains { $0.exerciseId == id }
            if isUsed {
                tables.exercises.update(id) { $0.isArchived = true }
                return .archived
            }
            tables.exercises.removeAll { $0.id == id }
            return .deleted
        }
    }
}
