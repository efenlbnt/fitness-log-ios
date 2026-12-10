#if DEBUG
    import Domain

    /// Yalnızca `#Preview`'lar için sabit listeli, yazmaları yok sayan repository.
    struct PreviewRoutineRepository: RoutineRepository {
        var routines: [Routine] = {
            let exercises = PreviewExerciseRepository().exercises
            return [
                Routine(
                    id: 1,
                    name: "Push Day",
                    exercises: exercises.prefix(2).enumerated().map { index, exercise in
                        RoutineExercise(
                            id: Int64(index + 1), exercise: exercise, position: index, targetSets: 3, targetReps: 8)
                    }
                ),
                Routine(
                    id: 2,
                    name: "Full Body",
                    exercises: exercises.enumerated().map { index, exercise in
                        RoutineExercise(
                            id: Int64(index + 10), exercise: exercise, position: index, targetSets: 3, restSec: 60)
                    }
                ),
            ]
        }()

        func observeRoutines() -> any AsyncSequence<[Routine], any Error> & Sendable {
            AsyncThrowingStream { $0.yield(routines) }
        }

        func observeRoutine(id: Int64) -> any AsyncSequence<Routine?, any Error> & Sendable {
            AsyncThrowingStream { $0.yield(routines.first { $0.id == id }) }
        }

        func saveRoutine(_ routine: Routine) async throws -> Int64 { routine.id }

        func deleteRoutine(id: Int64) async throws {}
    }
#endif
