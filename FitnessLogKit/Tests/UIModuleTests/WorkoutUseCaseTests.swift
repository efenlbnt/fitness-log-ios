import Domain
import Foundation
import TestSupport
import Testing

/// Antrenman kaydı use case'leri fake repository'lerle (spec §5). Saf parçalar (`CompleteSet.prepare`, ipucu
/// kuralı) `DomainTests`'te, repository kuralları sözleşme testlerinde; burada use case'in repository'yle birlikte
/// davranışı test edilir. `DomainTests` `TestSupport`'a bağlı olmadığı için bu dosya `UIModuleTests`'tedir.
@MainActor
struct WorkoutUseCaseTests {
    private let store = InMemoryStore()
    private let workouts: FakeWorkoutRepository
    private let exercises: FakeExerciseRepository
    private let now = Date(timeIntervalSince1970: 1_700_000_000)
    private let clock: AppClock

    init() {
        workouts = FakeWorkoutRepository(store: store)
        exercises = FakeExerciseRepository(store: store)
        clock = .fixed(now)
    }

    // MARK: - StartWorkout

    @Test func startWithoutActiveWorkoutCreatesOneStartedNow() async throws {
        let id = try await StartWorkout(repository: workouts, clock: clock)()

        let active = try await activeWorkout()
        #expect(active?.id == id)
        #expect(active?.startedAt == now)
        #expect(active?.exercises.isEmpty == true)
    }

    @Test func startWithActiveWorkoutReturnsItsIdAndCreatesNothing() async throws {
        let existing = try await workouts.createWorkout(startedAt: now.addingTimeInterval(-600), name: "Push")

        let id = try await StartWorkout(repository: workouts, clock: clock)()

        #expect(id == existing)
        #expect(try await firstValue(workouts.observeWorkout(id: existing + 1)) == .some(nil))
    }

    // MARK: - ObserveActiveWorkout

    @Test func observeWithoutActiveWorkoutEmitsNil() async throws {
        let recorder = Recorder(ObserveActiveWorkout(repository: workouts)())
        defer { recorder.cancel() }

        try await eventually { !recorder.values.isEmpty }
        #expect(recorder.values == [nil])
    }

    @Test func observeCombinesActiveWorkoutWithCompletedSetsOfLatestFinishedWorkout() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        try await addFinishedWorkout(
            startedAt: now.addingTimeInterval(-86_400), exerciseId: benchId,
            sets: [completedSet(weightKg: 60, reps: 8), WorkoutSet(position: 0, weightKg: 99, reps: 1)],
            to: workouts)
        let workoutId = try await workouts.createWorkout(startedAt: now, name: nil)
        try await AddExercisesToWorkout(repository: workouts)(workoutId: workoutId, exerciseIds: [benchId])

        let recorder = Recorder(ObserveActiveWorkout(repository: workouts)())
        defer { recorder.cancel() }

        try await eventually { recorder.last != nil }
        let active = try #require(recorder.last?.flatMap { $0 })
        #expect(active.workout.id == workoutId)
        #expect(active.previousSets[benchId]?.map(\.weightKg) == [60])
        #expect(active.previousSets[benchId]?.map(\.reps) == [8])
    }

    @Test func addedExerciseArrivesWithItsPreviousSets() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let squatId = try await addLibraryExercise("Squat", to: exercises)
        try await addFinishedWorkout(
            startedAt: now.addingTimeInterval(-86_400), exerciseId: squatId,
            sets: [completedSet(weightKg: 100, reps: 5)], to: workouts)
        let workoutId = try await workouts.createWorkout(startedAt: now, name: nil)
        try await AddExercisesToWorkout(repository: workouts)(workoutId: workoutId, exerciseIds: [benchId])
        try await eventually { store.observerCount == 0 }  // kurulumdaki okumaların gözlemcileri ayrı görevde gider
        let recorder = Recorder(ObserveActiveWorkout(repository: workouts)())
        defer { recorder.cancel() }
        try await eventually { recorder.last??.workout.exercises.count == 1 }

        try await AddExercisesToWorkout(repository: workouts)(workoutId: workoutId, exerciseIds: [squatId])

        try await eventually { recorder.last??.workout.exercises.count == 2 }
        #expect(recorder.last??.previousSets[squatId]?.map(\.weightKg) == [100])
        // Yeni egzersiz hiçbir yayında ipuçsuz görünmez (sonradan dolan ipucu yok).
        let withSquat = recorder.values.compactMap { $0 }.filter {
            $0.workout.exercises.contains { $0.exercise.id == squatId }
        }
        #expect(withSquat.allSatisfy { $0.previousSets[squatId] != nil })
    }

    @Test func observeEmitsNilWhenTheWorkoutIsFinished() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let workoutId = try await workouts.createWorkout(startedAt: now, name: nil)
        _ = try await workouts.addExercise(workoutId: workoutId, exerciseId: benchId, targetReps: nil, restSec: nil)
        let recorder = Recorder(ObserveActiveWorkout(repository: workouts)())
        defer { recorder.cancel() }
        try await eventually { recorder.last??.workout.id == workoutId }

        try await workouts.finishWorkout(id: workoutId, finishedAt: now.addingTimeInterval(60))

        try await eventually { recorder.last == .some(nil) }
    }

    @Test func cancellingTheConsumerEndsTheSourceObservations() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let workoutId = try await workouts.createWorkout(startedAt: now, name: nil)
        try await AddExercisesToWorkout(repository: workouts)(workoutId: workoutId, exerciseIds: [benchId])
        try await eventually { store.observerCount == 0 }  // kurulumdaki okumaların gözlemcileri ayrı görevde gider
        let recorder = Recorder(ObserveActiveWorkout(repository: workouts)())
        try await eventually { !recorder.values.isEmpty }
        #expect(store.observerCount == 2)  // devam eden antrenman + önceki setler

        recorder.cancel()

        try await eventually { store.observerCount == 0 }
    }

    // MARK: - AddExercisesToWorkout

    @Test func addExercisesAppendsInOrderEachWithOneEmptySetAllowingDuplicates() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let squatId = try await addLibraryExercise("Squat", to: exercises)
        let rowId = try await addLibraryExercise("Row", to: exercises)
        let workoutId = try await workouts.createWorkout(startedAt: now, name: nil)
        _ = try await workouts.addExercise(workoutId: workoutId, exerciseId: benchId, targetReps: 8, restSec: 60)

        try await AddExercisesToWorkout(repository: workouts)(
            workoutId: workoutId, exerciseIds: [rowId, squatId, rowId])

        let added = try #require(try await activeWorkout()).exercises
        #expect(added.map(\.exercise.id) == [benchId, rowId, squatId, rowId])
        #expect(added.map(\.position) == [0, 1, 2, 3])
        #expect(Set(added.map(\.id)).count == 4)
        for workoutExercise in added.dropFirst() {
            #expect(workoutExercise.targetReps == nil)
            #expect(workoutExercise.restSec == nil)
            #expect(workoutExercise.sets.count == 1)
            let set = try #require(workoutExercise.sets.first)
            #expect(set == WorkoutSet(id: set.id, position: 0))
        }
    }

    // MARK: - CompleteSet

    @Test func completeFillsOnlyEmptyFieldsFromHintAndWritesValuesWithCompletionOnce() async throws {
        let setId = try await activeWorkoutWithOneEmptySet()
        let recorder = Recorder(workouts.observeActiveWorkout())
        defer { recorder.cancel() }
        try await eventually { !recorder.values.isEmpty }

        let result = try await CompleteSet(repository: workouts)(
            WorkoutSet(id: setId, position: 0, weightKg: 70), type: .weightReps,
            hint: WorkoutSet(position: 0, weightKg: 60, reps: 8))

        let expected = WorkoutSet(id: setId, position: 0, weightKg: 70, reps: 8, completed: true)
        #expect(result == .completed(expected))
        #expect(try await storedSet(id: setId) == expected)
        // Değerler ve `completed` tek yazımda: ara bir "değer yazılı ama tamamlanmamış" durum yayılmadı.
        try await eventually { recorder.values.count == 2 }
        let states = recorder.values.compactMap { $0?.exercises.first?.sets.first }
        #expect(states == [WorkoutSet(id: setId, position: 0), expected])
    }

    @Test func completeWithMissingValuesReportsThemAndWritesNothing() async throws {
        let setId = try await activeWorkoutWithOneEmptySet()

        let result = try await CompleteSet(repository: workouts)(
            WorkoutSet(id: setId, position: 0, weightKg: 70), type: .weightReps, hint: nil)

        #expect(result == .missingValues([.reps]))
        #expect(try await storedSet(id: setId) == WorkoutSet(id: setId, position: 0))
    }

    // MARK: - FinishWorkout

    @Test func finishKeepsOnlyCompletedSetsDropsEmptyExercisesAndFinishesNow() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let squatId = try await addLibraryExercise("Squat", to: exercises)
        let workoutId = try await workouts.createWorkout(startedAt: now.addingTimeInterval(-3_600), name: nil)
        let bench = try await workouts.addExercise(
            workoutId: workoutId, exerciseId: benchId, targetReps: nil, restSec: nil)
        let squat = try await workouts.addExercise(
            workoutId: workoutId, exerciseId: squatId, targetReps: nil, restSec: nil)
        let keptId = try await workouts.addSet(workoutExerciseId: bench, set: completedSet(weightKg: 60, reps: 8))
        _ = try await workouts.addSet(workoutExerciseId: bench, set: WorkoutSet(position: 0, weightKg: 60))
        _ = try await workouts.addSet(workoutExerciseId: squat, set: WorkoutSet(position: 0, reps: 5))

        let result = try await FinishWorkout(repository: workouts, clock: clock)(workoutId: workoutId)

        #expect(result == .finished)
        let finished = try #require(try await currentValue(workouts.observeWorkout(id: workoutId)))
        #expect(finished.finishedAt == now)
        #expect(finished.exercises.map(\.id) == [bench])
        #expect(finished.exercises.first?.sets.map(\.id) == [keptId])
        #expect(try await activeWorkout() == nil)
    }

    @Test func finishWithoutCompletedSetsChangesNothing() async throws {
        let setId = try await activeWorkoutWithOneEmptySet()
        let before = try await activeWorkout()

        let result = try await FinishWorkout(repository: workouts, clock: clock)(
            workoutId: try #require(before?.id))

        #expect(result == .noCompletedSets)
        let after = try await activeWorkout()
        #expect(after == before)
        #expect(after?.exercises.first?.sets.map(\.id) == [setId])
    }

    @Test func finishingADiscardedWorkoutReturnsNotFoundWithoutThrowing() async throws {
        let workoutId = try await workouts.createWorkout(startedAt: now, name: nil)
        try await DiscardWorkout(repository: workouts)(workoutId: workoutId)

        let result = try await FinishWorkout(repository: workouts, clock: clock)(workoutId: workoutId)

        #expect(result == .notFound)
        #expect(try await firstValue(workouts.observeWorkout(id: workoutId)) == .some(nil))
    }

    // MARK: - DiscardWorkout

    @Test func discardDeletesTheWorkoutAndKeepsHistory() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let historyId = try await addFinishedWorkout(
            startedAt: now.addingTimeInterval(-86_400), exerciseId: benchId,
            sets: [completedSet(weightKg: 60, reps: 8)], to: workouts)
        _ = try await activeWorkoutWithOneEmptySet(exerciseId: benchId)
        let workoutId = try #require(try await activeWorkout()?.id)

        try await DiscardWorkout(repository: workouts)(workoutId: workoutId)

        #expect(try await firstValue(workouts.observeWorkout(id: workoutId)) == .some(nil))
        #expect(try await activeWorkout() == nil)
        #expect(try await firstValue(workouts.observeFinishedWorkouts())?.map(\.id) == [historyId])
    }

    // MARK: - Yardımcılar

    private func activeWorkout() async throws -> Workout? {
        try await currentValue(workouts.observeActiveWorkout())
    }

    private func storedSet(id: Int64) async throws -> WorkoutSet? {
        try await activeWorkout()?.exercises.flatMap(\.sets).first { $0.id == id }
    }

    /// Şimdi başlamış, tek egzersizli (verilmezse yeni "Bench Press") ve tek boş setli antrenman; setin id'si.
    private func activeWorkoutWithOneEmptySet(exerciseId: Int64? = nil) async throws -> Int64 {
        let exerciseId =
            if let exerciseId { exerciseId } else { try await addLibraryExercise("Bench Press", to: exercises) }
        let workoutId = try await workouts.createWorkout(startedAt: now, name: nil)
        try await AddExercisesToWorkout(repository: workouts)(workoutId: workoutId, exerciseIds: [exerciseId])
        return try #require(try await activeWorkout()?.exercises.first?.sets.first?.id)
    }
}
