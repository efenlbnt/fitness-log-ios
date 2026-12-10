import Domain
import Foundation
import Testing

/// `WorkoutRepository`'nin geçmiş (spec §7) metotları: tarih aralıklı gözlem, `restoreWorkout`,
/// `saveEditedWorkout`. Fake ve GRDB implementasyonu aynı testlerden geçer.
struct WorkoutHistoryContractTests {
    // MARK: - Tarih aralığı

    @Test(arguments: RepositoryKind.allCases)
    func intervalIncludesStartAndExcludesEndAtMillisecondPrecision(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let interval = DateInterval(start: TestDates.early, end: TestDates.middle)
        let millisecond: TimeInterval = 0.001
        let beforeStart = try await makeFinishedWorkout(at: interval.start - millisecond, in: repositories)
        let atStart = try await makeFinishedWorkout(at: interval.start, in: repositories)
        let beforeEnd = try await makeFinishedWorkout(at: interval.end - millisecond, in: repositories)
        let atEnd = try await makeFinishedWorkout(at: interval.end, in: repositories)

        let ids = try await currentValue(repositories.workouts.observeFinishedWorkouts(in: interval)).map(\.id)

        #expect(ids == [beforeEnd, atStart])
        #expect(!ids.contains(beforeStart))
        #expect(!ids.contains(atEnd))
    }

    @Test(arguments: RepositoryKind.allCases)
    func intervalExcludesActiveWorkout(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let finished = try await makeFinishedWorkout(at: TestDates.middle, in: repositories)
        _ = try await repositories.workouts.createWorkout(startedAt: TestDates.middle, name: nil)

        let ids = try await currentValue(
            repositories.workouts.observeFinishedWorkouts(in: DateInterval(start: TestDates.early, end: TestDates.late))
        ).map(\.id)

        #expect(ids == [finished])
    }

    @Test(arguments: RepositoryKind.allCases)
    func intervalIsSortedByStartDescendingThenIdDescending(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let early = try await makeFinishedWorkout(at: TestDates.early, in: repositories)
        let middleFirst = try await makeFinishedWorkout(at: TestDates.middle, in: repositories)
        let middleSecond = try await makeFinishedWorkout(at: TestDates.middle, in: repositories)

        let ids = try await currentValue(
            repositories.workouts.observeFinishedWorkouts(in: DateInterval(start: TestDates.early, end: TestDates.late))
        ).map(\.id)

        #expect(ids == [middleSecond, middleFirst, early])
    }

    @Test(arguments: RepositoryKind.allCases)
    func intervalReemitsWhenWorkoutIsFinishedOrDeletedInside(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let interval = DateInterval(start: TestDates.early, end: TestDates.late)
        var values = observe(repositories.workouts.observeFinishedWorkouts(in: interval)).makeAsyncIterator()
        #expect(try await values.next { _ in true } == [])

        let id = try await repositories.workouts.createWorkout(startedAt: TestDates.middle, name: nil)
        try await repositories.workouts.finishWorkout(id: id, finishedAt: TestDates.late)
        #expect(try await values.next { !$0.isEmpty }.map(\.id) == [id])

        try await repositories.workouts.deleteWorkout(id: id)
        #expect(try await values.next { $0.isEmpty } == [])
    }

    // MARK: - Geri yükleme

    @Test(arguments: RepositoryKind.allCases)
    func restoreAfterDeleteWritesSameIdsAndAllFields(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        var workout = try await makeRichWorkout(in: repositories)
        // Notu yazan tek metot `saveEditedWorkout`; geri yüklemenin notu da yazdığı böyle doğrulanır.
        workout.note = "Felt strong"
        try await repositories.workouts.deleteWorkout(id: workout.id)
        #expect(try await currentValue(repositories.workouts.observeWorkout(id: workout.id)) == nil)

        try await repositories.workouts.restoreWorkout(workout)

        #expect(try await currentValue(repositories.workouts.observeWorkout(id: workout.id)) == workout)
        #expect(try await currentValue(repositories.workouts.observeFinishedWorkouts()) == [workout])
    }

    @Test(arguments: RepositoryKind.allCases)
    func restoreOfExistingWorkoutThrowsAndWritesNothing(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let workout = try await makeRichWorkout(in: repositories)
        var changed = workout
        changed.name = "Changed"

        await #expect(throws: (any Error).self) {
            try await repositories.workouts.restoreWorkout(changed)
        }

        #expect(try await currentValue(repositories.workouts.observeFinishedWorkouts()) == [workout])
    }

    @Test(arguments: RepositoryKind.allCases)
    func restoreWithExistingSetIdThrowsAndWritesNothing(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let deleted = try await makeRichWorkout(in: repositories)
        let other = try await makeRichWorkout(in: repositories)
        try await repositories.workouts.deleteWorkout(id: deleted.id)
        var restored = deleted
        restored.exercises[1].sets[0].id = other.exercises[0].sets[0].id

        await #expect(throws: (any Error).self) {
            try await repositories.workouts.restoreWorkout(restored)
        }

        #expect(try await currentValue(repositories.workouts.observeWorkout(id: deleted.id)) == nil)
        #expect(try await currentValue(repositories.workouts.observeFinishedWorkouts()) == [other])
    }

    @Test(arguments: RepositoryKind.allCases)
    func restoreWithMissingExerciseThrowsAndWritesNothing(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        var workout = try await makeRichWorkout(in: repositories)
        try await repositories.workouts.deleteWorkout(id: workout.id)
        workout.exercises[1].exercise.id += 100

        await #expect(throws: (any Error).self) {
            try await repositories.workouts.restoreWorkout(workout)
        }

        #expect(try await currentValue(repositories.workouts.observeWorkout(id: workout.id)) == nil)
    }

    // MARK: - Düzenleme kaydı

    @Test(arguments: RepositoryKind.allCases)
    func saveEditedWritesNameNoteAndSyncsSets(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let original = try await makeRichWorkout(in: repositories)
        var edited = original
        edited.name = "Edited"
        edited.note = "Note"
        edited.startedAt = TestDates.late
        edited.finishedAt = nil
        edited.exercises[0].targetReps = 99
        edited.exercises[0].restSec = 999
        let kept = original.exercises[0].sets[1]
        edited.exercises[0].sets = [
            WorkoutSet(id: kept.id, position: 0, weightKg: 70, reps: 6, durationSec: nil, rpe: 9, completed: false),
            WorkoutSet(position: 1, weightKg: 40, reps: 12, completed: true),
        ]

        try await repositories.workouts.saveEditedWorkout(edited)

        let saved = try #require(try await currentValue(repositories.workouts.observeWorkout(id: original.id)))
        #expect(saved.name == "Edited")
        #expect(saved.note == "Note")
        #expect(saved.startedAt == original.startedAt)
        #expect(saved.finishedAt == original.finishedAt)
        #expect(saved.exercises.map(\.targetReps) == original.exercises.map(\.targetReps))
        #expect(saved.exercises.map(\.restSec) == original.exercises.map(\.restSec))
        let sets = saved.exercises[0].sets
        #expect(sets.count == 2)
        #expect(sets[0] == edited.exercises[0].sets[0])
        #expect(!original.exercises.flatMap(\.sets).map(\.id).contains(sets[1].id))
        var expectedNew = edited.exercises[0].sets[1]
        expectedNew.id = sets[1].id
        #expect(sets[1] == expectedNew)
        #expect(saved.exercises[1] == original.exercises[1])
    }

    @Test(arguments: RepositoryKind.allCases)
    func saveEditedRemovesOmittedExerciseWithSetsAndWritesPositions(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let original = try await makeRichWorkout(in: repositories)
        let bench = original.exercises[0].exercise
        #expect(try await currentValue(repositories.workouts.observePreviousSets(exerciseIds: [bench.id])).count == 1)
        var edited = original
        edited.exercises = [original.exercises[1]]
        edited.exercises[0].position = 0
        edited.exercises[0].exercise = bench

        try await repositories.workouts.saveEditedWorkout(edited)

        let saved = try #require(try await currentValue(repositories.workouts.observeWorkout(id: original.id)))
        var expected = original.exercises[1]
        expected.position = 0
        #expect(saved.exercises == [expected])
        // Çıkarılan egzersizin tamamlanmış setleri artık hiçbir yerde yok.
        #expect(try await currentValue(repositories.workouts.observePreviousSets(exerciseIds: [bench.id])) == [:])
    }

    @Test(arguments: RepositoryKind.allCases)
    func saveEditedWithForeignWorkoutExerciseThrowsAndWritesNothing(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let original = try await makeRichWorkout(in: repositories)
        let other = try await makeRichWorkout(in: repositories)
        var edited = original
        edited.name = "Edited"
        edited.exercises = [original.exercises[0], other.exercises[0]]

        await #expect(throws: (any Error).self) {
            try await repositories.workouts.saveEditedWorkout(edited)
        }

        #expect(try await currentValue(repositories.workouts.observeWorkout(id: original.id)) == original)
        #expect(try await currentValue(repositories.workouts.observeWorkout(id: other.id)) == other)
    }

    @Test(arguments: RepositoryKind.allCases)
    func saveEditedOfMissingWorkoutIsNoOp(kind: RepositoryKind) async throws {
        let repositories = try makeRepositories(kind)
        let original = try await makeRichWorkout(in: repositories)
        var missing = original
        missing.id += 100
        missing.name = "Edited"

        try await repositories.workouts.saveEditedWorkout(missing)

        #expect(try await currentValue(repositories.workouts.observeFinishedWorkouts()) == [original])
    }

    // MARK: - Yardımcılar

    /// `startedAt` anında başlayan boş, bitmiş antrenman oluşturur ve id'sini döndürür.
    private func makeFinishedWorkout(at startedAt: Date, in repositories: Repositories) async throws -> Int64 {
        let id = try await repositories.workouts.createWorkout(startedAt: startedAt, name: nil)
        try await repositories.workouts.finishWorkout(id: id, finishedAt: TestDates.late)
        return id
    }

    /// Adı, hedefleri, ms'li zamanları ve tüm set değerleri dolu iki egzersizli bitmiş antrenman; her çağrıda yeni
    /// egzersizlerle.
    private func makeRichWorkout(in repositories: Repositories) async throws -> Workout {
        let bench = try await insertExercise("bench", into: repositories.exercises)
        let curl = try await insertExercise("curl", into: repositories.exercises)
        let routineId = try await repositories.routines.saveRoutine(
            Routine(
                name: "Push",
                exercises: [
                    RoutineExercise(exercise: bench, position: 0, targetSets: 2, targetReps: 8, restSec: 120),
                    RoutineExercise(exercise: curl, position: 1, targetSets: 1, targetReps: 12, restSec: 60),
                ]
            )
        )
        let id = try #require(
            try await repositories.workouts.createWorkoutFromRoutine(
                routineId: routineId, startedAt: Date(timeIntervalSince1970: 1_700_000_000.123))
        )
        let created = try #require(try await currentValue(repositories.workouts.observeWorkout(id: id)))
        for (index, set) in created.exercises.flatMap(\.sets).enumerated() {
            var filled = set
            filled.weightKg = 50 + Double(index)
            filled.reps = 5 + index
            filled.rpe = 7.5
            filled.completed = true
            try await repositories.workouts.updateSet(filled)
        }
        try await repositories.workouts.finishWorkout(
            id: id, finishedAt: Date(timeIntervalSince1970: 1_700_003_600.456))
        return try #require(try await currentValue(repositories.workouts.observeWorkout(id: id)))
    }
}
