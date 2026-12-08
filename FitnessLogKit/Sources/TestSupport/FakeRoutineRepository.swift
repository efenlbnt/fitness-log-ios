import Domain

/// `RoutineRepository`'nin bellek içi fake'i; sözleşme protokolün doc-comment'indedir. Egzersizleri çözümlemek
/// için `FakeExerciseRepository` ile aynı `InMemoryStore`'u almalıdır.
public final class FakeRoutineRepository: RoutineRepository {
    private let store: InMemoryStore

    public init(store: InMemoryStore) {
        self.store = store
    }

    public func observeRoutines() -> any AsyncSequence<[Routine], any Error> & Sendable {
        store.observe { tables in
            tables.routines.rows
                .sorted { $0.name.nocasePrecedes($1.name, tieBreak: $0.id < $1.id) }
                .map(tables.routine)
        }
    }

    public func observeRoutine(id: Int64) -> any AsyncSequence<Routine?, any Error> & Sendable {
        store.observe { tables in
            tables.routines.row(id).map(tables.routine)
        }
    }

    public func saveRoutine(_ routine: Routine) async throws -> Int64 {
        try store.write { tables in
            let isNew = routine.id == 0
            guard isNew || tables.routines.row(routine.id) != nil,
                routine.exercises.allSatisfy({ tables.exercises.row($0.exercise.id) != nil })
            else { throw NotFoundError() }

            let routineId: Int64
            if isNew {
                routineId = tables.routines.insert { RoutineRow(id: $0, name: routine.name) }
            } else {
                routineId = routine.id
                tables.routines.update(routineId) { $0.name = routine.name }
                tables.routineExercises.removeAll { $0.routineId == routineId }
            }
            for item in routine.exercises {
                _ = tables.routineExercises.insert {
                    RoutineExerciseRow(
                        id: $0,
                        routineId: routineId,
                        exerciseId: item.exercise.id,
                        position: item.position,
                        targetSets: item.targetSets,
                        targetReps: item.targetReps,
                        restSec: item.restSec
                    )
                }
            }
            return routineId
        }
    }

    public func deleteRoutine(id: Int64) async throws {
        try store.write { tables in
            tables.routineExercises.removeAll { $0.routineId == id }
            tables.routines.removeAll { $0.id == id }
        }
    }
}

extension Tables {
    fileprivate func routine(_ row: RoutineRow) -> Routine {
        let exercises = routineExercises.rows
            .filter { $0.routineId == row.id }
            .sorted { ($0.position, $0.id) < ($1.position, $1.id) }
            .compactMap { row -> RoutineExercise? in
                guard let exercise = self.exercises.row(row.exerciseId) else { return nil }
                return RoutineExercise(
                    id: row.id,
                    exercise: exercise,
                    position: row.position,
                    targetSets: row.targetSets,
                    targetReps: row.targetReps,
                    restSec: row.restSec
                )
            }
        return Routine(id: row.id, name: row.name, exercises: exercises)
    }
}
