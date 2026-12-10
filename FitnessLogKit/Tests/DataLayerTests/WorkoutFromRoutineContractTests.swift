import Domain
import Foundation
import Testing

/// `WorkoutRepository.createWorkoutFromRoutine` sözleşmesi; fake ve GRDB implementasyonu aynı testlerden geçer.
struct WorkoutFromRoutineContractTests {
    @Test(arguments: RepositoryKind.allCases)
    func createsActiveWorkoutCopyingRoutineWithEmptySets(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let curl = try await insertExercise("curl", into: repositories.exercises)
        let routineId = try await repositories.routines.saveRoutine(
            Routine(
                name: "Push",
                exercises: [
                    RoutineExercise(exercise: curl, position: 7, targetSets: 2, targetReps: 12, restSec: 60),
                    RoutineExercise(exercise: bench, position: 3, targetSets: 3, targetReps: nil, restSec: 120),
                ]
            )
        )
        let startedAt = Date(timeIntervalSince1970: 1_700_000_000.0006)

        let id = try #require(
            try await repositories.workouts.createWorkoutFromRoutine(routineId: routineId, startedAt: startedAt))

        let workout = try #require(try await currentValue(repositories.workouts.observeActiveWorkout()))
        #expect(workout.id == id)
        #expect(workout.name == "Push")
        #expect(workout.startedAt == Date(timeIntervalSince1970: 1_700_000_000.001))
        #expect(workout.finishedAt == nil)
        #expect(workout.exercises.map(\.exercise) == [bench, curl])
        #expect(workout.exercises.map(\.position) == [0, 1])
        #expect(workout.exercises.map(\.targetReps) == [nil, 12])
        #expect(workout.exercises.map(\.restSec) == [120, 60])
        #expect(workout.exercises.map { $0.sets.map(\.position) } == [[0, 1, 2], [0, 1]])
        for set in workout.exercises.flatMap(\.sets) {
            #expect(set == WorkoutSet(id: set.id, position: set.position))
        }
    }

    @Test(arguments: RepositoryKind.allCases)
    func equalRoutinePositionsAreOrderedById(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let curl = try await insertExercise("curl", into: repositories.exercises)
        let squat = try await insertExercise("squat", into: repositories.exercises)
        let routineId = try await repositories.routines.saveRoutine(
            Routine(
                name: "Mixed",
                exercises: [
                    RoutineExercise(exercise: curl, position: 1, targetSets: 1),
                    RoutineExercise(exercise: bench, position: 1, targetSets: 1),
                    RoutineExercise(exercise: squat, position: 0, targetSets: 1),
                ]
            )
        )

        let id = try #require(
            try await repositories.workouts.createWorkoutFromRoutine(routineId: routineId, startedAt: TestDates.early))

        let workout = try #require(try await currentValue(repositories.workouts.observeWorkout(id: id)))
        #expect(workout.exercises.map(\.exercise) == [squat, curl, bench])
        #expect(workout.exercises.map(\.position) == [0, 1, 2])
    }

    @Test(arguments: RepositoryKind.allCases)
    func missingRoutineReturnsNilAndWritesNothing(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let routineId = try await repositories.routines.saveRoutine(Routine(name: "Push"))

        let id = try await repositories.workouts.createWorkoutFromRoutine(
            routineId: routineId + 100, startedAt: TestDates.early)

        #expect(id == nil)
        #expect(try await currentValue(repositories.workouts.observeActiveWorkout()) == nil)
        #expect(try await currentValue(repositories.workouts.observeFinishedWorkouts()) == [])
    }

    @Test(arguments: RepositoryKind.allCases)
    func routineWithoutExercisesCreatesEmptyNamedWorkout(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let routineId = try await repositories.routines.saveRoutine(Routine(name: "Empty"))

        let id = try #require(
            try await repositories.workouts.createWorkoutFromRoutine(routineId: routineId, startedAt: TestDates.early))

        #expect(
            try await currentValue(repositories.workouts.observeWorkout(id: id))
                == Workout(id: id, startedAt: TestDates.early, name: "Empty"))
    }

    @Test(arguments: RepositoryKind.allCases)
    func workoutIsNotLinkedToRoutine(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let curl = try await insertExercise("curl", into: repositories.exercises)
        let routineId = try await repositories.routines.saveRoutine(
            Routine(
                name: "Push",
                exercises: [RoutineExercise(exercise: bench, position: 0, targetSets: 2, targetReps: 8, restSec: 90)]
            )
        )
        let id = try #require(
            try await repositories.workouts.createWorkoutFromRoutine(routineId: routineId, startedAt: TestDates.early))
        let before = try await currentValue(repositories.workouts.observeWorkout(id: id))

        _ = try await repositories.routines.saveRoutine(
            Routine(
                id: routineId,
                name: "Pull",
                exercises: [RoutineExercise(exercise: curl, position: 0, targetSets: 5, targetReps: 3, restSec: 30)]
            )
        )
        #expect(try await currentValue(repositories.workouts.observeWorkout(id: id)) == before)

        try await repositories.routines.deleteRoutine(id: routineId)
        #expect(try await currentValue(repositories.workouts.observeWorkout(id: id)) == before)
    }

    @Test(arguments: RepositoryKind.allCases)
    func createsNewWorkoutEvenWhenAnotherIsActive(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let existing = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        let routineId = try await repositories.routines.saveRoutine(Routine(name: "Push"))

        let id = try #require(
            try await repositories.workouts.createWorkoutFromRoutine(routineId: routineId, startedAt: TestDates.late))

        #expect(id != existing)
        #expect(try await currentValue(repositories.workouts.observeActiveWorkout())?.id == id)
        #expect(try await currentValue(repositories.workouts.observeWorkout(id: existing))?.finishedAt == nil)
    }
}
