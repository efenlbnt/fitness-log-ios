#if DEBUG
    import Domain
    import Foundation

    /// Yalnızca `#Preview`'lar için: devam eden antrenmanı olmayan, yazmaları yok sayan repository. `finished`
    /// bitmiş antrenmanlar olarak okunur (Geçmiş önizlemeleri).
    struct PreviewWorkoutRepository: WorkoutRepository {
        var finished: [Workout] = []

        func observeActiveWorkout() -> any AsyncSequence<Workout?, any Error> & Sendable {
            AsyncThrowingStream { $0.yield(nil) }
        }

        func observeFinishedWorkouts() -> any AsyncSequence<[Workout], any Error> & Sendable {
            AsyncThrowingStream { [finished] in $0.yield(finished) }
        }

        func observeWorkout(id: Int64) -> any AsyncSequence<Workout?, any Error> & Sendable {
            AsyncThrowingStream { [finished] in $0.yield(finished.first { $0.id == id }) }
        }

        func observePreviousSets(exerciseIds: Set<Int64>)
            -> any AsyncSequence<[Int64: [WorkoutSet]], any Error> & Sendable
        {
            AsyncThrowingStream { $0.yield([:]) }
        }

        func createWorkout(startedAt: Date, name: String?) async throws -> Int64 { 0 }

        func observeFinishedWorkouts(in interval: DateInterval) -> any AsyncSequence<[Workout], any Error> & Sendable {
            AsyncThrowingStream { [finished] in
                $0.yield(finished.filter { interval.start <= $0.startedAt && $0.startedAt < interval.end })
            }
        }

        func restoreWorkout(_ workout: Workout) async throws {}

        func saveEditedWorkout(_ workout: Workout) async throws {}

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

    extension PreviewWorkoutRepository {
        /// Bugünden geriye birkaç bitmiş antrenman (biri adsız, biri hacimsiz).
        static var sample: PreviewWorkoutRepository {
            let library = PreviewExerciseRepository().exercises
            let today = Calendar.current.startOfDay(for: .now)
            func workout(_ id: Int64, daysAgo: Int, hour: Int, name: String?, minutes: Int, note: String? = nil)
                -> Workout
            {
                let start = today.addingTimeInterval(TimeInterval(-daysAgo * 86_400 + hour * 3_600))
                return Workout(
                    id: id, startedAt: start, finishedAt: start.addingTimeInterval(TimeInterval(minutes * 60)),
                    name: name, note: note,
                    exercises: id == 2
                        ? [
                            WorkoutExercise(
                                id: id * 10, exercise: library[3], position: 0,
                                sets: [WorkoutSet(id: id * 100, position: 0, durationSec: 90, completed: true)])
                        ]
                        : [
                            WorkoutExercise(
                                id: id * 10, exercise: library[0], position: 0,
                                sets: [
                                    WorkoutSet(id: id * 100, position: 0, weightKg: 80, reps: 8, completed: true),
                                    WorkoutSet(id: id * 100 + 1, position: 1, weightKg: 82.5, reps: 6, completed: true),
                                ]),
                            WorkoutExercise(
                                id: id * 10 + 1, exercise: library[2], position: 1,
                                sets: [
                                    WorkoutSet(id: id * 100 + 2, position: 0, weightKg: 10, reps: 6, completed: true),
                                    WorkoutSet(id: id * 100 + 3, position: 1, reps: 8, completed: true),
                                ]),
                        ]
                )
            }
            return PreviewWorkoutRepository(finished: [
                workout(3, daysAgo: 0, hour: 7, name: "Push Day", minutes: 72, note: "Felt strong today."),
                workout(2, daysAgo: 2, hour: 18, name: nil, minutes: 15),
                workout(1, daysAgo: 5, hour: 19, name: "Pull", minutes: 55),
            ])
        }
    }

    extension PreviewWorkoutRepository {
        /// İlerleme önizlemeleri: son 12 haftada haftada 3 antrenman, Bench Press ve Sled Push'ta yavaş artan ağırlık.
        static var progressSample: PreviewWorkoutRepository {
            let library = PreviewExerciseRepository().exercises
            let today = Calendar.current.startOfDay(for: .now)
            let workouts = (0..<36).map { index -> Workout in
                let id = Int64(index + 1)
                // En eskisi 83 gün önce, sonra iki-üç günde bir; saat 07:00.
                let start = today.addingTimeInterval(TimeInterval(-(83 - index * 7 / 3) * 86_400 + 7 * 3_600))
                let bench = 70 + Double(index) * 0.75
                return Workout(
                    id: id, startedAt: start, finishedAt: start.addingTimeInterval(3_600), name: "Push",
                    exercises: [
                        WorkoutExercise(
                            id: id * 10, exercise: library[0], position: 0,
                            sets: [
                                WorkoutSet(id: id * 100, position: 0, weightKg: bench, reps: 8, completed: true),
                                WorkoutSet(
                                    id: id * 100 + 1, position: 1, weightKg: bench + 5, reps: 5, completed: true),
                            ]),
                        WorkoutExercise(
                            id: id * 10 + 1, exercise: library[4], position: 1,
                            sets: [
                                WorkoutSet(
                                    id: id * 100 + 2, position: 0, weightKg: 100 + Double(index % 6) * 10, reps: 10,
                                    completed: true)
                            ]),
                    ]
                )
            }
            return PreviewWorkoutRepository(finished: workouts)
        }
    }

    /// Yalnızca `#Preview`'lar için bildirim planlamayan planlayıcı.
    struct PreviewRestNotificationScheduler: RestNotificationScheduler {
        func requestAuthorizationIfNeeded() async {}
        func schedule(at date: Date) {}
        func cancel() {}
    }

    extension AppDependencies {
        static var preview: AppDependencies { preview(workoutRepository: PreviewWorkoutRepository()) }

        static func preview(workoutRepository: PreviewWorkoutRepository) -> AppDependencies {
            AppDependencies(
                clock: .system,
                exerciseRepository: PreviewExerciseRepository(),
                workoutRepository: workoutRepository,
                routineRepository: PreviewRoutineRepository(),
                restTimer: RestTimer(clock: .system, scheduler: PreviewRestNotificationScheduler()),
                restNotificationScheduler: PreviewRestNotificationScheduler()
            )
        }
    }
#endif
