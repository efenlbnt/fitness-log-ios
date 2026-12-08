import Domain
import Testing

/// `RoutineRepository` sözleşmesi; fake ve GRDB implementasyonu aynı testlerden geçer.
struct RoutineRepositoryContractTests {
    @Test(arguments: RepositoryKind.allCases)
    func saveNewRoutineStoresItWithChildrenByPosition(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let curl = try await insertExercise("curl", into: repositories.exercises)
        var values = observe(repositories.routines.observeRoutines()).makeAsyncIterator()
        #expect(try await values.next { _ in true } == [])

        let id = try await repositories.routines.saveRoutine(
            Routine(
                name: "Push",
                exercises: [
                    RoutineExercise(id: 77, exercise: curl, position: 2, targetSets: 3, targetReps: 12, restSec: 60),
                    RoutineExercise(exercise: bench, position: 0, targetSets: 5),
                ]
            )
        )

        let routine = try #require(try await values.next { !$0.isEmpty }.first)
        #expect(routine.id == id)
        #expect(routine.name == "Push")
        #expect(routine.exercises.map(\.exercise) == [bench, curl])
        #expect(routine.exercises.map(\.position) == [0, 2])
        #expect(routine.exercises.map(\.targetSets) == [5, 3])
        #expect(routine.exercises.map(\.targetReps) == [nil, 12])
        #expect(routine.exercises.map(\.restSec) == [nil, 60])
        #expect(!routine.exercises.map(\.id).contains(77))
        #expect(try await currentValue(repositories.routines.observeRoutine(id: id)) == routine)
    }

    @Test(arguments: RepositoryKind.allCases)
    func routinesAreSortedByNameNocaseThenId(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        for name in ["push", "Legs", "arms", "Push"] {
            _ = try await repositories.routines.saveRoutine(Routine(name: name))
        }

        let names = try await currentValue(repositories.routines.observeRoutines()).map(\.name)

        #expect(names == ["arms", "Legs", "push", "Push"])
    }

    @Test(arguments: RepositoryKind.allCases)
    func saveExistingRoutineReplacesNameAndExercises(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let curl = try await insertExercise("curl", into: repositories.exercises)
        let id = try await repositories.routines.saveRoutine(
            Routine(name: "Push", exercises: [RoutineExercise(exercise: bench, position: 0, targetSets: 3)]))
        var values = observe(repositories.routines.observeRoutine(id: id)).makeAsyncIterator()
        #expect(try await values.next { _ in true }?.name == "Push")

        let savedId = try await repositories.routines.saveRoutine(
            Routine(
                id: id,
                name: "Pull",
                exercises: [
                    RoutineExercise(exercise: bench, position: 5, targetSets: 2),
                    RoutineExercise(exercise: curl, position: 1, targetSets: 4, targetReps: 10),
                ]
            )
        )

        #expect(savedId == id)
        let routine = try #require(try await values.next { $0?.name == "Pull" })
        #expect(routine.exercises.map(\.exercise) == [curl, bench])
        #expect(routine.exercises.map(\.position) == [1, 5])
        #expect(routine.exercises.map(\.targetSets) == [4, 2])
        #expect(try await currentValue(repositories.routines.observeRoutines()).map(\.id) == [id])
    }

    @Test(arguments: RepositoryKind.allCases)
    func routineReflectsCurrentExerciseValues(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        var bench = try await insertExercise("bench", into: repositories.exercises)
        let id = try await repositories.routines.saveRoutine(
            Routine(name: "Push", exercises: [RoutineExercise(exercise: bench, position: 0, targetSets: 3)]))

        bench.name = "Bench Press"
        try await repositories.exercises.updateExercise(bench)

        #expect(
            try await currentValue(repositories.routines.observeRoutine(id: id))?.exercises.first?.exercise == bench)
    }

    @Test(arguments: RepositoryKind.allCases)
    func saveWithMissingRoutineOrExerciseThrowsAndWritesNothing(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let id = try await repositories.routines.saveRoutine(
            Routine(name: "Push", exercises: [RoutineExercise(exercise: bench, position: 0, targetSets: 3)]))
        let before = try await currentValue(repositories.routines.observeRoutines())
        var missingExercise = makeExercise("ghost")
        missingExercise.id = bench.id + 100
        let missingChild = RoutineExercise(exercise: missingExercise, position: 1, targetSets: 1)
        let validChild = RoutineExercise(exercise: bench, position: 0, targetSets: 1)

        await #expect(throws: (any Error).self) {
            try await repositories.routines.saveRoutine(Routine(id: id + 100, name: "Ghost", exercises: [validChild]))
        }
        await #expect(throws: (any Error).self) {
            try await repositories.routines.saveRoutine(
                Routine(id: id, name: "Changed", exercises: [validChild, missingChild]))
        }
        await #expect(throws: (any Error).self) {
            try await repositories.routines.saveRoutine(Routine(name: "New", exercises: [validChild, missingChild]))
        }

        #expect(try await currentValue(repositories.routines.observeRoutines()) == before)
    }

    @Test(arguments: RepositoryKind.allCases)
    func deleteRoutineRemovesIt(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let deleted = try await repositories.routines.saveRoutine(
            Routine(name: "Push", exercises: [RoutineExercise(exercise: bench, position: 0, targetSets: 3)]))
        let kept = try await repositories.routines.saveRoutine(Routine(name: "Pull"))
        var values = observe(repositories.routines.observeRoutine(id: deleted)).makeAsyncIterator()
        #expect(try await values.next { _ in true } != nil)

        try await repositories.routines.deleteRoutine(id: deleted)

        #expect(try await values.next { $0 == nil } == nil)
        #expect(try await currentValue(repositories.routines.observeRoutines()).map(\.id) == [kept])
    }

    @Test(arguments: RepositoryKind.allCases)
    func deleteOfMissingRoutineIsNoOp(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let id = try await repositories.routines.saveRoutine(Routine(name: "Push"))

        try await repositories.routines.deleteRoutine(id: id + 100)

        #expect(try await currentValue(repositories.routines.observeRoutines()).map(\.id) == [id])
    }
}
