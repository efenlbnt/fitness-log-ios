import Domain
import Foundation
import Testing

/// `WorkoutRepository`'nin sağlık senkron kuyruğuna ekleme sözleşmesi (spec §9); fake ve GRDB implementasyonu aynı
/// testlerden geçer. Saat `TestDates.late`'te sabit: ilk ekleme version'ı onun milisaniyesi, sonraki her ekleme +1.
struct WorkoutHealthSyncQueueContractTests {
    private let nowMillis: Int64 = 1_700_007_200_000

    @Test(arguments: RepositoryKind.allCases)
    func finishQueuesTheWorkout(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let id = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)

        try await repositories.workouts.finishWorkout(id: id, finishedAt: TestDates.middle)

        #expect(try await queue(repositories) == [PendingHealthSync(workoutId: id, version: nowMillis)])
    }

    @Test(arguments: RepositoryKind.allCases)
    func finishKeepingCompletedSetsQueuesOnlyWhenFinished(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let empty = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        let done = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        let workoutExerciseId = try await repositories.workouts.addExercise(
            workoutId: done, exerciseId: bench.id, targetReps: nil, restSec: nil)
        _ = try await repositories.workouts.addSet(
            workoutExerciseId: workoutExerciseId, set: WorkoutSet(position: 0, reps: 5, completed: true))

        let missing = try await repositories.workouts.finishWorkoutKeepingCompletedSets(
            id: 99, finishedAt: TestDates.late)
        let noSets = try await repositories.workouts.finishWorkoutKeepingCompletedSets(
            id: empty, finishedAt: TestDates.late)
        #expect([missing, noSets] == [.notFound, .noCompletedSets])
        #expect(try await queue(repositories) == [])

        let finished = try await repositories.workouts.finishWorkoutKeepingCompletedSets(
            id: done, finishedAt: TestDates.late)

        #expect(finished == .finished)
        #expect(try await queue(repositories) == [PendingHealthSync(workoutId: done, version: nowMillis)])
    }

    @Test(arguments: RepositoryKind.allCases)
    func editQueuesAgainWithAHigherVersion(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        var workout = try await finishedWorkout(in: repositories)
        workout.note = "Edited"

        try await repositories.workouts.saveEditedWorkout(workout)
        try await repositories.workouts.saveEditedWorkout(workout)

        #expect(try await queue(repositories) == [PendingHealthSync(workoutId: workout.id, version: nowMillis + 2)])
    }

    @Test(arguments: RepositoryKind.allCases)
    func deleteOfFinishedWorkoutQueuesItButCancellingTheActiveOneDoesNot(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let finished = try await finishedWorkout(in: repositories)
        try await repositories.healthSync.deleteIfVersion(workoutId: finished.id, version: nowMillis)
        let active = try await repositories.workouts.createWorkout(startedAt: TestDates.late, name: nil)

        try await repositories.workouts.deleteWorkout(id: active)
        try await repositories.workouts.deleteWorkout(id: 99)
        #expect(try await queue(repositories) == [])

        try await repositories.workouts.deleteWorkout(id: finished.id)

        #expect(try await queue(repositories) == [PendingHealthSync(workoutId: finished.id, version: nowMillis)])
    }

    @Test(arguments: RepositoryKind.allCases)
    func restoreQueuesOnlyAFinishedWorkout(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let finished = try await finishedWorkout(in: repositories)
        let activeId = try await repositories.workouts.createWorkout(startedAt: TestDates.late, name: nil)
        let active = try #require(try await currentValue(repositories.workouts.observeWorkout(id: activeId)))
        try await repositories.workouts.deleteWorkout(id: finished.id)
        try await repositories.workouts.deleteWorkout(id: activeId)
        try await repositories.healthSync.deleteIfVersion(workoutId: finished.id, version: nowMillis + 1)

        try await repositories.workouts.restoreWorkout(active)
        #expect(try await queue(repositories) == [])

        try await repositories.workouts.restoreWorkout(finished)

        #expect(try await queue(repositories) == [PendingHealthSync(workoutId: finished.id, version: nowMillis)])
    }

    @Test(arguments: RepositoryKind.allCases)
    func failedRestoreQueuesNothing(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let finished = try await finishedWorkout(in: repositories)
        try await repositories.healthSync.deleteIfVersion(workoutId: finished.id, version: nowMillis)

        await #expect(throws: (any Error).self) {
            try await repositories.workouts.restoreWorkout(finished)
        }

        #expect(try await queue(repositories) == [])
    }

    @Test(arguments: RepositoryKind.allCases)
    func activeWorkoutOperationsAndMissingIdsQueueNothing(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let routineId = try await repositories.routines.saveRoutine(
            Routine(name: "Push", exercises: [RoutineExercise(exercise: bench, position: 0, targetSets: 1)]))
        _ = try await repositories.workouts.createWorkoutFromRoutine(routineId: routineId, startedAt: TestDates.early)
        let workoutId = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        let workoutExerciseId = try await repositories.workouts.addExercise(
            workoutId: workoutId, exerciseId: bench.id, targetReps: nil, restSec: nil)
        try await repositories.workouts.addExercises(workoutId: workoutId, exerciseIds: [bench.id])
        let setId = try await repositories.workouts.addSet(
            workoutExerciseId: workoutExerciseId, set: WorkoutSet(position: 0))
        try await repositories.workouts.updateSet(WorkoutSet(id: setId, position: 0, reps: 5, completed: true))
        try await repositories.workouts.deleteSet(id: setId)
        try await repositories.workouts.removeExercise(workoutExerciseId: workoutExerciseId)
        try await repositories.workouts.finishWorkout(id: 99, finishedAt: TestDates.late)
        try await repositories.workouts.saveEditedWorkout(Workout(id: 99, startedAt: TestDates.early))

        #expect(try await queue(repositories) == [])
    }

    /// Bitmiş, egzersizsiz bir antrenman; bitirme onu `nowMillis` ile kuyruğa ekler.
    private func finishedWorkout(in repositories: Repositories) async throws -> Workout {
        let id = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: "Push")
        try await repositories.workouts.finishWorkout(id: id, finishedAt: TestDates.middle)
        return try #require(try await currentValue(repositories.workouts.observeWorkout(id: id)))
    }

    private func queue(_ repositories: Repositories) async throws -> [PendingHealthSync] {
        try await repositories.healthSync.pendingEntries()
    }
}
