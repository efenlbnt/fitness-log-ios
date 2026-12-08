import Domain
import Testing

/// `ExerciseRepository` sözleşmesi; fake ve GRDB implementasyonu aynı testlerden geçer.
struct ExerciseRepositoryContractTests {
    @Test(arguments: RepositoryKind.allCases)
    func observerReceivesCurrentValueThenAddedExercise(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        var values = observe(repositories.exercises.observeExercises()).makeAsyncIterator()
        #expect(try await values.next { _ in true } == [])

        let id = try await repositories.exercises.addExercise(makeExercise("bench"))

        let exercises = try await values.next { !$0.isEmpty }
        var expected = makeExercise("bench")
        expected.id = id
        #expect(exercises == [expected])
    }

    @Test(arguments: RepositoryKind.allCases)
    func addIgnoresGivenId(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        var exercise = makeExercise("bench")
        exercise.id = 42

        let id = try await repositories.exercises.addExercise(exercise)

        #expect(id != 42)
        #expect(try await currentValue(repositories.exercises.observeExercises()).map(\.id) == [id])
    }

    @Test(arguments: RepositoryKind.allCases)
    func listIsSortedByNameNocaseThenId(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        for name in ["bench", "squat", "Arnold", "Squat", "curl"] {
            _ = try await repositories.exercises.addExercise(makeExercise(name))
        }

        let names = try await currentValue(repositories.exercises.observeExercises()).map(\.name)

        // "squat" ile "Squat" NOCASE'te eşit: önce eklenen (küçük id) önce gelir.
        #expect(names == ["Arnold", "bench", "curl", "squat", "Squat"])
    }

    @Test(arguments: RepositoryKind.allCases)
    func archivedExercisesAreNotListed(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        _ = try await repositories.exercises.addExercise(makeExercise("archived", isArchived: true))
        var visible = try await insertExercise("visible", into: repositories.exercises)
        _ = try await insertExercise("other", into: repositories.exercises)

        visible.isArchived = true
        try await repositories.exercises.updateExercise(visible)

        #expect(try await currentValue(repositories.exercises.observeExercises()).map(\.name) == ["other"])
    }

    @Test(arguments: RepositoryKind.allCases)
    func updateReplacesAllFields(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let original = try await insertExercise("bench", into: repositories.exercises)
        let updated = Exercise(
            id: original.id,
            name: "Bench Press",
            nameTr: "Göğüs Pres",
            muscleGroup: .triceps,
            equipment: .dumbbell,
            type: .bodyweightReps,
            isCustom: false
        )

        try await repositories.exercises.updateExercise(updated)

        #expect(try await currentValue(repositories.exercises.observeExercises()) == [updated])
    }

    @Test(arguments: RepositoryKind.allCases)
    func updateOfMissingIdIsNoOp(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let existing = try await insertExercise("bench", into: repositories.exercises)
        var missing = makeExercise("ghost")
        missing.id = existing.id + 100

        try await repositories.exercises.updateExercise(missing)

        #expect(try await currentValue(repositories.exercises.observeExercises()) == [existing])
    }
}
