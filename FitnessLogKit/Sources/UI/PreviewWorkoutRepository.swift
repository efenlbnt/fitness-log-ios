#if DEBUG
    import Domain
    import Foundation

    /// Yalnızca `#Preview`'lar için: devam eden antrenmanı olmayan, yazmaları yok sayan repository.
    struct PreviewWorkoutRepository: WorkoutRepository {
        func observeActiveWorkout() -> any AsyncSequence<Workout?, any Error> & Sendable {
            AsyncThrowingStream { $0.yield(nil) }
        }

        func observeFinishedWorkouts() -> any AsyncSequence<[Workout], any Error> & Sendable {
            AsyncThrowingStream { $0.yield([]) }
        }

        func observeWorkout(id: Int64) -> any AsyncSequence<Workout?, any Error> & Sendable {
            AsyncThrowingStream { $0.yield(nil) }
        }

        func observePreviousSets(exerciseIds: Set<Int64>)
            -> any AsyncSequence<[Int64: [WorkoutSet]], any Error> & Sendable
        {
            AsyncThrowingStream { $0.yield([:]) }
        }

        func createWorkout(startedAt: Date, name: String?) async throws -> Int64 { 0 }

        func createWorkoutFromRoutine(routineId: Int64, startedAt: Date) async throws -> Int64? { nil }

        func finishWorkout(id: Int64, finishedAt: Date) async throws {}

        func finishWorkoutKeepingCompletedSets(id: Int64, finishedAt: Date) async throws -> FinishWorkoutResult {
            .notFound
        }

        func deleteWorkout(id: Int64) async throws {}

        func addExercise(workoutId: Int64, exerciseId: Int64, targetReps: Int?, restSec: Int?) async throws -> Int64 {
            0
        }

        func addExercises(workoutId: Int64, exerciseIds: [Int64]) async throws {}

        func removeExercise(workoutExerciseId: Int64) async throws {}

        func addSet(workoutExerciseId: Int64, set: WorkoutSet) async throws -> Int64 { 0 }

        func updateSet(_ set: WorkoutSet) async throws {}

        func deleteSet(id: Int64) async throws {}
    }

    /// Yalnızca `#Preview`'lar için bildirim planlamayan planlayıcı.
    struct PreviewRestNotificationScheduler: RestNotificationScheduler {
        func requestAuthorizationIfNeeded() async {}
        func schedule(at date: Date) {}
        func cancel() {}
    }

    extension AppDependencies {
        static var preview: AppDependencies {
            AppDependencies(
                clock: .system,
                exerciseRepository: PreviewExerciseRepository(),
                workoutRepository: PreviewWorkoutRepository(),
                routineRepository: PreviewRoutineRepository(),
                restTimer: RestTimer(clock: .system, scheduler: PreviewRestNotificationScheduler()),
                restNotificationScheduler: PreviewRestNotificationScheduler()
            )
        }
    }
#endif
