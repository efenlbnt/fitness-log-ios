import Domain
import Foundation
import Testing

/// Antrenman kaydı akışının `WorkoutRepository` sözleşmesi ("önceki" setler, tamamlanmışlarla bitirme, toplu
/// egzersiz ekleme); fake ve GRDB implementasyonu aynı testlerden geçer.
struct WorkoutRecordingContractTests {
    // MARK: - observePreviousSets

    @Test(arguments: RepositoryKind.allCases)
    func previousSetsComeFromLatestStartedFinishedWorkoutThenLargestId(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        _ = try await addFinishedWorkout(startedAt: TestDates.early, sets: [(bench.id, [completed(10)])], repositories)
        _ = try await addFinishedWorkout(startedAt: TestDates.late, sets: [(bench.id, [completed(20)])], repositories)
        _ = try await addFinishedWorkout(startedAt: TestDates.late, sets: [(bench.id, [completed(30)])], repositories)
        _ = try await addFinishedWorkout(startedAt: TestDates.middle, sets: [(bench.id, [completed(40)])], repositories)

        let previous = try await currentValue(repositories.workouts.observePreviousSets(exerciseIds: [bench.id]))

        #expect(previous.keys.sorted() == [bench.id])
        #expect(previous[bench.id]?.map(\.reps) == [30])
    }

    @Test(arguments: RepositoryKind.allCases)
    func previousSetsContainOnlyCompletedSetsInOrderAcrossRepeatedOccurrences(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let curl = try await insertExercise("curl", into: repositories.exercises)
        _ = try await addFinishedWorkout(
            startedAt: TestDates.early,
            sets: [
                (bench.id, [completed(1), WorkoutSet(position: 0, reps: 99), completed(2)]),
                (curl.id, [completed(50)]),
                (bench.id, [completed(3)]),
            ],
            repositories
        )

        let previous = try await currentValue(
            repositories.workouts.observePreviousSets(exerciseIds: [bench.id, curl.id]))

        #expect(previous[bench.id]?.map(\.reps) == [1, 2, 3])
        #expect(previous[bench.id]?.allSatisfy(\.completed) == true)
        #expect(previous[curl.id]?.map(\.reps) == [50])
        #expect(previous[bench.id]?.first == WorkoutSet(id: 1, position: 0, reps: 1, completed: true))
    }

    @Test(arguments: RepositoryKind.allCases)
    func activeWorkoutAndFinishedWorkoutWithoutCompletedSetsAreSkipped(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let curl = try await insertExercise("curl", into: repositories.exercises)
        _ = try await addFinishedWorkout(startedAt: TestDates.early, sets: [(bench.id, [completed(5)])], repositories)
        _ = try await addFinishedWorkout(
            startedAt: TestDates.middle, sets: [(bench.id, [WorkoutSet(position: 0, reps: 8)])], repositories)
        let active = try await repositories.workouts.createWorkout(startedAt: TestDates.late, name: nil)
        try await addExercise(bench.id, sets: [completed(12)], to: active, repositories)
        try await addExercise(curl.id, sets: [completed(15)], to: active, repositories)

        let previous = try await currentValue(
            repositories.workouts.observePreviousSets(exerciseIds: [bench.id, curl.id]))

        #expect(previous == [bench.id: [WorkoutSet(id: 1, position: 0, reps: 5, completed: true)]])
    }

    @Test(arguments: RepositoryKind.allCases)
    func emptyExerciseIdsEmitEmptyDictionary(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        _ = try await addFinishedWorkout(startedAt: TestDates.early, sets: [(bench.id, [completed(5)])], repositories)

        #expect(try await currentValue(repositories.workouts.observePreviousSets(exerciseIds: [])) == [:])
    }

    @Test(arguments: RepositoryKind.allCases)
    func newlyFinishedWorkoutUpdatesPreviousSets(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        var values = observe(repositories.workouts.observePreviousSets(exerciseIds: [bench.id])).makeAsyncIterator()
        #expect(try await values.next { _ in true } == [:])

        _ = try await addFinishedWorkout(startedAt: TestDates.early, sets: [(bench.id, [completed(5)])], repositories)
        #expect(try await values.next { !$0.isEmpty }[bench.id]?.map(\.reps) == [5])

        _ = try await addFinishedWorkout(startedAt: TestDates.late, sets: [(bench.id, [completed(7)])], repositories)
        #expect(try await values.next { $0[bench.id]?.map(\.reps) == [7] }.count == 1)
    }

    // MARK: - finishWorkoutKeepingCompletedSets

    @Test(arguments: RepositoryKind.allCases)
    func finishKeepsOnlyCompletedSetsAndExercisesWithThemWithoutRenumbering(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let curl = try await insertExercise("curl", into: repositories.exercises)
        let workoutId = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        try await addExercise(curl.id, sets: [WorkoutSet(position: 0, reps: 1)], to: workoutId, repositories)
        try await addExercise(
            bench.id, sets: [WorkoutSet(position: 0, reps: 2), completed(3), WorkoutSet(position: 0, reps: 4)],
            to: workoutId, repositories)
        try await addExercise(curl.id, sets: [], to: workoutId, repositories)
        let before = try #require(try await currentValue(repositories.workouts.observeWorkout(id: workoutId)))

        let result = try await repositories.workouts.finishWorkoutKeepingCompletedSets(
            id: workoutId, finishedAt: TestDates.late)

        #expect(result == .finished)
        let after = try #require(try await currentValue(repositories.workouts.observeWorkout(id: workoutId)))
        var expectedExercise = before.exercises[1]
        expectedExercise.sets = [before.exercises[1].sets[1]]
        #expect(after.finishedAt == TestDates.late)
        #expect(after.exercises == [expectedExercise])
        #expect(after.exercises[0].position == 1)
        #expect(after.exercises[0].sets[0].position == 1)
        #expect(try await currentValue(repositories.workouts.observeActiveWorkout()) == nil)
    }

    @Test(arguments: RepositoryKind.allCases)
    func finishWithoutCompletedSetsChangesNothing(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let workoutId = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        try await addExercise(bench.id, sets: [WorkoutSet(position: 0, reps: 5)], to: workoutId, repositories)
        try await addExercise(bench.id, sets: [], to: workoutId, repositories)
        let before = try await currentValue(repositories.workouts.observeWorkout(id: workoutId))

        let result = try await repositories.workouts.finishWorkoutKeepingCompletedSets(
            id: workoutId, finishedAt: TestDates.late)

        #expect(result == .noCompletedSets)
        #expect(try await currentValue(repositories.workouts.observeWorkout(id: workoutId)) == before)
        #expect(try await currentValue(repositories.workouts.observeActiveWorkout())?.id == workoutId)
    }

    @Test(arguments: RepositoryKind.allCases)
    func finishMissingWorkoutReturnsNotFoundAndChangesNothing(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let workoutId = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        try await addExercise(bench.id, sets: [completed(5), WorkoutSet(position: 0)], to: workoutId, repositories)
        let before = try await currentValue(repositories.workouts.observeWorkout(id: workoutId))

        let result = try await repositories.workouts.finishWorkoutKeepingCompletedSets(
            id: workoutId + 100, finishedAt: TestDates.late)

        #expect(result == .notFound)
        #expect(try await currentValue(repositories.workouts.observeWorkout(id: workoutId)) == before)
        #expect(try await currentValue(repositories.workouts.observeFinishedWorkouts()) == [])
    }

    // MARK: - addExercises

    @Test(arguments: RepositoryKind.allCases)
    func addExercisesAppendsInOrderEachWithOneEmptySet(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let curl = try await insertExercise("curl", into: repositories.exercises)
        let workoutId = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        let existing = try await repositories.workouts.addExercise(
            workoutId: workoutId, exerciseId: bench.id, targetReps: 8, restSec: 90)

        try await repositories.workouts.addExercises(workoutId: workoutId, exerciseIds: [curl.id, bench.id, curl.id])

        let workout = try #require(try await currentValue(repositories.workouts.observeWorkout(id: workoutId)))
        #expect(workout.exercises.first?.id == existing)
        #expect(workout.exercises.first?.sets == [])
        let added = Array(workout.exercises.dropFirst())
        #expect(added.map(\.exercise) == [curl, bench, curl])
        #expect(added.map(\.position) == [1, 2, 3])
        #expect(added.allSatisfy { $0.targetReps == nil && $0.restSec == nil })
        for item in added {
            let setId = try #require(item.sets.first?.id)
            #expect(setId != 0)
            #expect(item.sets == [WorkoutSet(id: setId, position: 0)])
        }
    }

    @Test(arguments: RepositoryKind.allCases)
    func addExercisesWithAnyMissingIdThrowsAndWritesNothing(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let workoutId = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        let before = try await currentValue(repositories.workouts.observeWorkout(id: workoutId))

        await #expect(throws: (any Error).self) {
            try await repositories.workouts.addExercises(
                workoutId: workoutId, exerciseIds: [bench.id, bench.id + 100])
        }
        await #expect(throws: (any Error).self) {
            try await repositories.workouts.addExercises(workoutId: workoutId + 100, exerciseIds: [bench.id])
        }

        #expect(try await currentValue(repositories.workouts.observeWorkout(id: workoutId)) == before)
        #expect(try await currentValue(repositories.workouts.observeWorkout(id: workoutId + 100)) == nil)
    }

    @Test(arguments: RepositoryKind.allCases)
    func addExercisesWithEmptyListWritesNothing(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let workoutId = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)

        try await repositories.workouts.addExercises(workoutId: workoutId, exerciseIds: [])

        #expect(try await currentValue(repositories.workouts.observeWorkout(id: workoutId))?.exercises == [])
    }
}

// MARK: - Yardımcılar

private func completed(_ reps: Int) -> WorkoutSet {
    WorkoutSet(position: 0, reps: reps, completed: true)
}

/// `workoutId`'li antrenmanın sonuna egzersizi `sets` ile ekler.
private func addExercise(
    _ exerciseId: Int64,
    sets: [WorkoutSet],
    to workoutId: Int64,
    _ repositories: Repositories
) async throws {
    let workoutExerciseId = try await repositories.workouts.addExercise(
        workoutId: workoutId, exerciseId: exerciseId, targetReps: nil, restSec: nil)
    for set in sets {
        _ = try await repositories.workouts.addSet(workoutExerciseId: workoutExerciseId, set: set)
    }
}

/// `sets`'teki egzersizleri sırayla içeren, `startedAt`'te başlayıp hemen biten bir antrenman ekler.
private func addFinishedWorkout(
    startedAt: Date,
    sets: [(exerciseId: Int64, sets: [WorkoutSet])],
    _ repositories: Repositories
) async throws -> Int64 {
    let workoutId = try await repositories.workouts.createWorkout(startedAt: startedAt, name: nil)
    for item in sets {
        try await addExercise(item.exerciseId, sets: item.sets, to: workoutId, repositories)
    }
    try await repositories.workouts.finishWorkout(id: workoutId, finishedAt: startedAt)
    return workoutId
}
