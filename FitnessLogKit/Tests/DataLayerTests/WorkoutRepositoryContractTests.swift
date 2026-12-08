import Domain
import Testing

/// `WorkoutRepository` sözleşmesi; fake ve GRDB implementasyonu aynı testlerden geçer.
struct WorkoutRepositoryContractTests {
    // MARK: - Oluşturma, aktif ve bitmiş antrenmanlar

    @Test(arguments: RepositoryKind.allCases)
    func createdWorkoutIsActive(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        var values = observe(repositories.workouts.observeActiveWorkout()).makeAsyncIterator()
        #expect(try await values.next { _ in true } == .some(nil))

        let id = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: "Push")

        let expected = Workout(id: id, startedAt: TestDates.early, name: "Push")
        #expect(try await values.next { $0 != nil } == expected)
        #expect(try await currentValue(repositories.workouts.observeWorkout(id: id)) == expected)
        #expect(try await currentValue(repositories.workouts.observeFinishedWorkouts()) == [])
    }

    @Test(arguments: RepositoryKind.allCases)
    func activeWorkoutIsLatestStartedThenLargestId(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        _ = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        let late = try await repositories.workouts.createWorkout(startedAt: TestDates.late, name: nil)
        let earlySecond = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)

        #expect(try await currentValue(repositories.workouts.observeActiveWorkout())?.id == late)

        try await repositories.workouts.finishWorkout(id: late, finishedAt: TestDates.late)

        #expect(try await currentValue(repositories.workouts.observeActiveWorkout())?.id == earlySecond)
    }

    @Test(arguments: RepositoryKind.allCases)
    func finishMovesWorkoutToFinishedList(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let id = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)

        try await repositories.workouts.finishWorkout(id: id, finishedAt: TestDates.middle)

        let expected = Workout(id: id, startedAt: TestDates.early, finishedAt: TestDates.middle)
        #expect(try await currentValue(repositories.workouts.observeActiveWorkout()) == nil)
        #expect(try await currentValue(repositories.workouts.observeFinishedWorkouts()) == [expected])
        #expect(try await currentValue(repositories.workouts.observeWorkout(id: id)) == expected)
    }

    @Test(arguments: RepositoryKind.allCases)
    func finishedWorkoutsAreSortedByStartDescendingThenIdDescending(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let early = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        let lateFirst = try await repositories.workouts.createWorkout(startedAt: TestDates.late, name: nil)
        let lateSecond = try await repositories.workouts.createWorkout(startedAt: TestDates.late, name: nil)
        let active = try await repositories.workouts.createWorkout(startedAt: TestDates.middle, name: nil)
        for id in [early, lateFirst, lateSecond] {
            try await repositories.workouts.finishWorkout(id: id, finishedAt: TestDates.late)
        }

        let ids = try await currentValue(repositories.workouts.observeFinishedWorkouts()).map(\.id)

        #expect(ids == [lateSecond, lateFirst, early])
        #expect(!ids.contains(active))
    }

    // MARK: - Egzersiz ve setler

    @Test(arguments: RepositoryKind.allCases)
    func addExerciseAppendsAtMaxPlusOneWithoutRenumbering(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let workoutId = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        let first = try await repositories.workouts.addExercise(
            workoutId: workoutId, exerciseId: bench.id, targetReps: 8, restSec: 90)
        let middle = try await repositories.workouts.addExercise(
            workoutId: workoutId, exerciseId: bench.id, targetReps: nil, restSec: nil)
        let last = try await repositories.workouts.addExercise(
            workoutId: workoutId, exerciseId: bench.id, targetReps: nil, restSec: nil)

        try await repositories.workouts.removeExercise(workoutExerciseId: middle)
        let appended = try await repositories.workouts.addExercise(
            workoutId: workoutId, exerciseId: bench.id, targetReps: nil, restSec: nil)

        let workout = try #require(try await currentValue(repositories.workouts.observeWorkout(id: workoutId)))
        #expect(workout.exercises.map(\.id) == [first, last, appended])
        #expect(workout.exercises.map(\.position) == [0, 2, 3])
        #expect(
            workout.exercises[0] == WorkoutExercise(id: first, exercise: bench, position: 0, targetReps: 8, restSec: 90)
        )
    }

    @Test(arguments: RepositoryKind.allCases)
    func addSetAppendsAtMaxPlusOneIgnoringGivenIdAndPosition(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let workoutExerciseId = try await makeWorkoutExercise(in: repositories).workoutExerciseId
        let given = WorkoutSet(id: 99, position: 99, weightKg: 60, reps: 5, durationSec: nil, rpe: 8, completed: true)
        let first = try await repositories.workouts.addSet(workoutExerciseId: workoutExerciseId, set: given)
        let middle = try await repositories.workouts.addSet(workoutExerciseId: workoutExerciseId, set: given)
        let last = try await repositories.workouts.addSet(workoutExerciseId: workoutExerciseId, set: given)

        try await repositories.workouts.deleteSet(id: middle)
        let appended = try await repositories.workouts.addSet(workoutExerciseId: workoutExerciseId, set: given)

        let sets = try await currentSets(of: workoutExerciseId, in: repositories)
        #expect(!sets.map(\.id).contains(99))
        #expect(sets.map(\.id) == [first, last, appended])
        #expect(sets.map(\.position) == [0, 2, 3])
        var expectedFirst = given
        expectedFirst.id = first
        expectedFirst.position = 0
        #expect(sets[0] == expectedFirst)
    }

    @Test(arguments: RepositoryKind.allCases)
    func updateSetChangesValuesButKeepsPosition(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let workoutExerciseId = try await makeWorkoutExercise(in: repositories).workoutExerciseId
        _ = try await repositories.workouts.addSet(workoutExerciseId: workoutExerciseId, set: WorkoutSet(position: 0))
        let id = try await repositories.workouts.addSet(
            workoutExerciseId: workoutExerciseId, set: WorkoutSet(position: 0, weightKg: 50, reps: 10))
        let updated = WorkoutSet(
            id: id, position: 7, weightKg: 52.5, reps: nil, durationSec: 30, rpe: 9.5, completed: true)

        try await repositories.workouts.updateSet(updated)

        var expected = updated
        expected.position = 1
        #expect(try await currentSets(of: workoutExerciseId, in: repositories).last == expected)
    }

    @Test(arguments: RepositoryKind.allCases)
    func removeExerciseRemovesItsSetsAndKeepsSiblings(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let (workoutId, removed) = try await makeWorkoutExercise(in: repositories)
        let bench = try await insertExercise("curl", into: repositories.exercises)
        let kept = try await repositories.workouts.addExercise(
            workoutId: workoutId, exerciseId: bench.id, targetReps: nil, restSec: nil)
        _ = try await repositories.workouts.addSet(workoutExerciseId: removed, set: WorkoutSet(position: 0, reps: 5))
        let keptSet = try await repositories.workouts.addSet(
            workoutExerciseId: kept, set: WorkoutSet(position: 0, reps: 8))

        try await repositories.workouts.removeExercise(workoutExerciseId: removed)

        let workout = try #require(try await currentValue(repositories.workouts.observeWorkout(id: workoutId)))
        #expect(workout.exercises.map(\.id) == [kept])
        #expect(workout.exercises[0].position == 1)
        #expect(workout.exercises[0].sets.map(\.id) == [keptSet])
        await #expect(throws: (any Error).self) {
            try await repositories.workouts.addSet(workoutExerciseId: removed, set: WorkoutSet(position: 0))
        }
    }

    @Test(arguments: RepositoryKind.allCases)
    func workoutReflectsCurrentExerciseValues(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let (workoutId, _) = try await makeWorkoutExercise(in: repositories)
        var exercise = try #require(try await currentValue(repositories.exercises.observeExercises()).first)
        var values = observe(repositories.workouts.observeWorkout(id: workoutId)).makeAsyncIterator()

        exercise.name = "Bench Press"
        exercise.isArchived = true
        try await repositories.exercises.updateExercise(exercise)

        let workout = try await values.next { $0?.exercises.first?.exercise.name == "Bench Press" }
        #expect(workout?.exercises.first?.exercise == exercise)
    }

    // MARK: - Silme

    @Test(arguments: RepositoryKind.allCases)
    func deleteWorkoutRemovesItWithChildren(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let (workoutId, workoutExerciseId) = try await makeWorkoutExercise(in: repositories)
        _ = try await repositories.workouts.addSet(workoutExerciseId: workoutExerciseId, set: WorkoutSet(position: 0))
        var values = observe(repositories.workouts.observeWorkout(id: workoutId)).makeAsyncIterator()
        #expect(try await values.next { _ in true } != nil)

        try await repositories.workouts.deleteWorkout(id: workoutId)

        #expect(try await values.next { $0 == nil } == nil)
        #expect(try await currentValue(repositories.workouts.observeActiveWorkout()) == nil)
        await #expect(throws: (any Error).self) {
            try await repositories.workouts.addSet(workoutExerciseId: workoutExerciseId, set: WorkoutSet(position: 0))
        }
    }

    // MARK: - Hatalar ve no-op

    @Test(arguments: RepositoryKind.allCases)
    func addWithMissingParentOrExerciseThrowsAndWritesNothing(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let (workoutId, workoutExerciseId) = try await makeWorkoutExercise(in: repositories)
        let exerciseId = try #require(try await currentValue(repositories.exercises.observeExercises()).first?.id)
        let before = try await currentValue(repositories.workouts.observeWorkout(id: workoutId))

        await #expect(throws: (any Error).self) {
            try await repositories.workouts.addExercise(
                workoutId: workoutId + 100, exerciseId: exerciseId, targetReps: nil, restSec: nil)
        }
        await #expect(throws: (any Error).self) {
            try await repositories.workouts.addExercise(
                workoutId: workoutId, exerciseId: exerciseId + 100, targetReps: nil, restSec: nil)
        }
        await #expect(throws: (any Error).self) {
            try await repositories.workouts.addSet(
                workoutExerciseId: workoutExerciseId + 100, set: WorkoutSet(position: 0))
        }

        #expect(try await currentValue(repositories.workouts.observeWorkout(id: workoutId)) == before)
        #expect(try await currentValue(repositories.workouts.observeWorkout(id: workoutId + 100)) == nil)
    }

    @Test(arguments: RepositoryKind.allCases)
    func writesWithMissingIdsAreNoOps(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let (workoutId, workoutExerciseId) = try await makeWorkoutExercise(in: repositories)
        _ = try await repositories.workouts.addSet(
            workoutExerciseId: workoutExerciseId, set: WorkoutSet(position: 0, reps: 5))
        let before = try await currentValue(repositories.workouts.observeWorkout(id: workoutId))
        let missing: Int64 = 1_000

        try await repositories.workouts.finishWorkout(id: missing, finishedAt: TestDates.late)
        try await repositories.workouts.deleteWorkout(id: missing)
        try await repositories.workouts.removeExercise(workoutExerciseId: missing)
        try await repositories.workouts.updateSet(WorkoutSet(id: missing, position: 0, reps: 99))
        try await repositories.workouts.deleteSet(id: missing)

        #expect(try await currentValue(repositories.workouts.observeWorkout(id: workoutId)) == before)
        #expect(try await currentValue(repositories.workouts.observeFinishedWorkouts()) == [])
    }
}

/// Boş bir antrenman ve içinde "bench" egzersizini oluşturur.
private func makeWorkoutExercise(in repositories: Repositories) async throws -> (
    workoutId: Int64, workoutExerciseId: Int64
) {
    let bench = try await insertExercise("bench", into: repositories.exercises)
    let workoutId = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
    let workoutExerciseId = try await repositories.workouts.addExercise(
        workoutId: workoutId, exerciseId: bench.id, targetReps: nil, restSec: nil)
    return (workoutId, workoutExerciseId)
}

private func currentSets(of workoutExerciseId: Int64, in repositories: Repositories) async throws -> [WorkoutSet] {
    let workout = try #require(try await currentValue(repositories.workouts.observeActiveWorkout()))
    return try #require(workout.exercises.first { $0.id == workoutExerciseId }).sets
}
