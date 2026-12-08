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

    // MARK: - deleteOrArchive

    @Test(arguments: RepositoryKind.allCases)
    func unusedExerciseIsDeleted(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let squat = try await insertExercise("squat", into: repositories.exercises)

        #expect(try await repositories.exercises.deleteOrArchive(id: bench.id) == .deleted)

        #expect(try await currentValue(repositories.exercises.observeExercises()) == [squat])
        // Silindiği için artık antrenmana eklenemez.
        let workoutId = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        await #expect(throws: (any Error).self) {
            _ = try await repositories.workouts.addExercise(
                workoutId: workoutId, exerciseId: bench.id, targetReps: nil, restSec: nil)
        }
    }

    @Test(arguments: RepositoryKind.allCases)
    func exerciseUsedInWorkoutIsArchivedAndStaysInWorkout(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let workoutId = try await repositories.workouts.createWorkout(startedAt: TestDates.early, name: nil)
        _ = try await repositories.workouts.addExercise(
            workoutId: workoutId, exerciseId: bench.id, targetReps: nil, restSec: nil)

        #expect(try await repositories.exercises.deleteOrArchive(id: bench.id) == .archived)

        #expect(try await currentValue(repositories.exercises.observeExercises()) == [])
        let workout = try await currentValue(repositories.workouts.observeWorkout(id: workoutId))
        var archived = bench
        archived.isArchived = true
        #expect(workout?.exercises.map(\.exercise) == [archived])
    }

    @Test(arguments: RepositoryKind.allCases)
    func exerciseUsedInRoutineIsArchivedAndStaysInRoutine(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let routineId = try await repositories.routines.saveRoutine(
            Routine(name: "Push", exercises: [RoutineExercise(exercise: bench, position: 0, targetSets: 3)]))

        #expect(try await repositories.exercises.deleteOrArchive(id: bench.id) == .archived)

        #expect(try await currentValue(repositories.exercises.observeExercises()) == [])
        let routine = try await currentValue(repositories.routines.observeRoutine(id: routineId))
        #expect(routine?.exercises.map(\.exercise.isArchived) == [true])
    }

    @Test(arguments: RepositoryKind.allCases)
    func deleteOrArchiveOfMissingIdIsNoOpAndReturnsDeleted(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let existing = try await insertExercise("bench", into: repositories.exercises)

        #expect(try await repositories.exercises.deleteOrArchive(id: existing.id + 100) == .deleted)

        #expect(try await currentValue(repositories.exercises.observeExercises()) == [existing])
    }
}
