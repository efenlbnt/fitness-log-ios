import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// `ActiveWorkoutViewModel` durum geçişleri (spec §5, §11): yükleme, senkron alan metni ve anında yazma,
/// tamamlama (ipucundan doldurma, eksik alan, geri alma), set/egzersiz düzenleme, dinlenme sayacı, bitir/iptal
/// diyalogları ve yarışları, yazma hatası (son üçü `+Finish` dosyasında). `ActiveWorkoutViewModelTests`'teki temel
/// akışlar burada tekrarlanmaz.
@MainActor
struct ActiveWorkoutViewModelStateTests {
    let store = InMemoryStore()
    let workouts: FakeWorkoutRepository
    let exercises: FakeExerciseRepository
    let now = Date(timeIntervalSince1970: 1_700_000_000)
    let clock: AppClock
    let restTimer: RestTimer

    init() {
        workouts = FakeWorkoutRepository(store: store)
        exercises = FakeExerciseRepository(store: store)
        clock = .fixed(now)
        restTimer = RestTimer(clock: clock, scheduler: NoopRestNotificationScheduler())
    }

    // MARK: - Yükleme

    @Test func contentGoesFromLoadingToNoActiveWorkoutToActiveAndBack() async throws {
        let viewModel = makeViewModel()
        #expect(viewModel.uiState.content == .loading)

        let observation = Task { await viewModel.observeActiveWorkout() }
        defer { observation.cancel() }
        try await eventually { viewModel.uiState.content == .noActiveWorkout }

        let workoutId = try await StartWorkout(repository: workouts, clock: clock)()
        try await eventually { active(viewModel)?.workoutId == workoutId }

        try await DiscardWorkout(repository: workouts)(workoutId: workoutId)
        try await eventually { viewModel.uiState.content == .noActiveWorkout }
    }

    @Test func failedFirstReadShowsGenericErrorAndFallsBackToStart() async throws {
        let (reads, continuation) = AsyncThrowingStream<Workout?, any Error>.makeStream()
        let viewModel = makeViewModel(repository: StubWorkoutRepository(base: workouts, activeWorkout: reads))
        let observation = Task { await viewModel.observeActiveWorkout() }
        defer { observation.cancel() }

        continuation.finish(throwing: StubWorkoutRepository.ReadError())

        try await eventually { viewModel.uiState.content == .noActiveWorkout }
        #expect(viewModel.uiState.message?.kind == .genericError)
    }

    @Test func failedLaterReadShowsGenericErrorAndKeepsTheWorkout() async throws {
        let (reads, continuation) = AsyncThrowingStream<Workout?, any Error>.makeStream()
        let viewModel = makeViewModel(repository: StubWorkoutRepository(base: workouts, activeWorkout: reads))
        let observation = Task { await viewModel.observeActiveWorkout() }
        defer { observation.cancel() }
        let workoutId = try await StartWorkout(repository: workouts, clock: clock)()
        continuation.yield(try await storedWorkout())
        try await eventually { active(viewModel)?.workoutId == workoutId }

        continuation.finish(throwing: StubWorkoutRepository.ReadError())

        try await eventually { viewModel.uiState.message?.kind == .genericError }
        #expect(active(viewModel)?.workoutId == workoutId)
    }

    // MARK: - Egzersiz ekleme / çıkarma, set ekleme / silme

    @Test func pickedExercisesAreAppendedInPickedOrderEachWithOneEmptySet() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let squatId = try await addLibraryExercise("Squat", to: exercises)
        let viewModel = makeViewModel()
        _ = try await StartWorkout(repository: workouts, clock: clock)()
        let observation = Task { await viewModel.observeActiveWorkout() }
        defer { observation.cancel() }
        try await eventually { active(viewModel) != nil }

        viewModel.onEvent(.addExercisesTapped)
        #expect(viewModel.uiState.isPickerPresented)
        viewModel.onEvent(.pickerDismissed)
        #expect(!viewModel.uiState.isPickerPresented)
        viewModel.onEvent(.addExercisesTapped)
        viewModel.onEvent(.exercisesPicked([squatId, benchId, squatId]))
        #expect(!viewModel.uiState.isPickerPresented)

        try await eventually { active(viewModel)?.exercises.count == 3 }
        let added = try #require(active(viewModel)?.exercises)
        #expect(added.map(\.name) == ["Squat", "Bench Press", "Squat"])
        #expect(added.map(\.sets.count) == [1, 1, 1])
        for set in added.flatMap(\.sets) {
            #expect(!set.completed)
            #expect(viewModel.inputs[set.id] == SetInputText())
        }
    }

    @Test func removingAnExerciseRemovesItWithItsSets() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let squatId = try await addLibraryExercise("Squat", to: exercises)
        let viewModel = makeViewModel()
        let observation = try await activeSession(viewModel, picking: [benchId, squatId])
        defer { observation.cancel() }
        let bench = try #require(active(viewModel)?.exercises.first)

        viewModel.onEvent(.removeExerciseTapped(workoutExerciseId: bench.id))

        try await eventually { active(viewModel)?.exercises.map(\.name) == ["Squat"] }
        let stored = try await storedWorkout()
        #expect(stored?.exercises.map(\.exercise.id) == [squatId])
        #expect(viewModel.inputs[try #require(bench.sets.first?.id)] == nil)
    }

    @Test func addedSetIsEmptyAndHintedByTheSetAbove() async throws {
        let viewModel = makeViewModel()
        let observation = try await activeSession(viewModel, picking: [addBenchPress()])
        defer { observation.cancel() }
        let exercise = try #require(active(viewModel)?.exercises.first)
        let firstId = try #require(exercise.sets.first?.id)
        viewModel.onEvent(.setTextChanged(setId: firstId, field: .weight, text: "60"))
        viewModel.onEvent(.setTextChanged(setId: firstId, field: .reps, text: "5"))

        viewModel.onEvent(.addSetTapped(workoutExerciseId: exercise.id))

        try await eventually { active(viewModel)?.exercises.first?.sets.count == 2 }
        let added = try #require(active(viewModel)?.exercises.first?.sets.last)
        #expect(added.index == 1)
        #expect(!added.completed)
        #expect(added.hint?.weightKg == 60)
        #expect(added.hint?.reps == 5)
        #expect(viewModel.inputs[added.id] == SetInputText())
        #expect(try await storedSet(id: added.id) == WorkoutSet(id: added.id, position: 1))
    }

    @Test func deletingASetRemovesItAndRenumbersTheRest() async throws {
        let viewModel = makeViewModel()
        let observation = try await activeSession(viewModel, picking: [addBenchPress()])
        defer { observation.cancel() }
        let exercise = try #require(active(viewModel)?.exercises.first)
        viewModel.onEvent(.addSetTapped(workoutExerciseId: exercise.id))
        try await eventually { active(viewModel)?.exercises.first?.sets.count == 2 }
        let ids = try #require(active(viewModel)?.exercises.first?.sets.map(\.id))

        viewModel.onEvent(.deleteSetTapped(setId: ids[0]))

        try await eventually { active(viewModel)?.exercises.first?.sets.map(\.id) == [ids[1]] }
        #expect(active(viewModel)?.exercises.first?.sets.first?.index == 0)
        #expect(viewModel.inputs[ids[0]] == nil)
        #expect(try await storedWorkout()?.exercises.first?.sets.map(\.id) == [ids[1]])
    }

    // MARK: - Alan metni

    @Test func fieldTextIsUpdatedSynchronouslyAndSavedParsed() async throws {
        let viewModel = makeViewModel()
        let observation = try await activeSession(viewModel, picking: [addBenchPress()])
        defer { observation.cancel() }
        let setId = try #require(firstSet(viewModel)?.id)

        // Hızlı yazım: her tuş senkron uygulanır, araya asenkron geri besleme girmez.
        for text in ["8", "82", "82,", "82,5"] {
            viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: text))
            #expect(viewModel.inputs[setId]?.weight == text)
        }
        await viewModel.lastWrite?.value

        #expect(try await storedSet(id: setId)?.weightKg == 82.5)
        #expect(viewModel.inputs[setId]?.weight == "82,5")
    }

    @Test func completingRightAfterChangingAStoredValueSavesTheNewValue() async throws {
        let viewModel = makeViewModel()
        let observation = try await activeSession(viewModel, picking: [addBenchPress()])
        defer { observation.cancel() }
        let setId = try #require(firstSet(viewModel)?.id)
        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "60"))
        viewModel.onEvent(.setTextChanged(setId: setId, field: .reps, text: "5"))
        await viewModel.lastWrite?.value

        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "62,5"))
        viewModel.onEvent(.completeTapped(setId: setId))
        await viewModel.lastWrite?.value

        #expect(
            try await storedSet(id: setId)
                == WorkoutSet(id: setId, position: 0, weightKg: 62.5, reps: 5, completed: true))
        #expect(viewModel.inputs[setId]?.weight == "62.5")  // tamamlanınca kayıtlı değerin metni (en_US)
    }

    // MARK: - Tamamlama

    @Test func completingFillsOnlyEmptyFieldsFromThePreviousWorkoutAndShowsThem() async throws {
        let benchId = try await addBenchPress()
        try await addFinishedWorkout(
            startedAt: now.addingTimeInterval(-86_400), exerciseId: benchId,
            sets: [completedSet(weightKg: 60, reps: 8)], to: workouts)
        let viewModel = makeViewModel()
        let observation = try await activeSession(viewModel, picking: [benchId])
        defer { observation.cancel() }
        try await eventually { firstSet(viewModel)?.previous != nil }
        let setId = try #require(firstSet(viewModel)?.id)
        #expect(firstSet(viewModel)?.hint?.weightKg == 60)
        #expect(firstSet(viewModel)?.hint?.reps == 8)

        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "70"))
        viewModel.onEvent(.completeTapped(setId: setId))
        await viewModel.lastWrite?.value

        #expect(
            try await storedSet(id: setId)
                == WorkoutSet(id: setId, position: 0, weightKg: 70, reps: 8, completed: true))
        #expect(viewModel.inputs[setId]?.weight == "70")
        #expect(viewModel.inputs[setId]?.reps == "8")
        #expect(firstSet(viewModel)?.completed == true)
    }

    nonisolated private static let requiredFields: [(ExerciseType, Set<SetField>)] = [
        (.weightReps, [.weight, .reps]), (.bodyweightReps, [.reps]), (.duration, [.duration]),
    ]

    @Test(arguments: requiredFields)
    func completingWithoutValuesHighlightsMissingFieldsAndWritesNothing(
        type: ExerciseType, missing: Set<SetField>
    ) async throws {
        let exerciseId = try await addLibraryExercise("Exercise", type: type, to: exercises)
        let viewModel = makeViewModel()
        let observation = try await activeSession(viewModel, picking: [exerciseId])
        defer { observation.cancel() }
        let setId = try #require(firstSet(viewModel)?.id)

        viewModel.onEvent(.completeTapped(setId: setId))
        await viewModel.lastWrite?.value

        #expect(firstSet(viewModel)?.missingFields == missing)
        #expect(firstSet(viewModel)?.completed == false)
        #expect(try await storedSet(id: setId) == WorkoutSet(id: setId, position: 0))
        #expect(restTimer.state == nil)
    }

    @Test func completingWithUnparsableTextHighlightsItInsteadOfUsingTheHint() async throws {
        let benchId = try await addBenchPress()
        try await addFinishedWorkout(
            startedAt: now.addingTimeInterval(-86_400), exerciseId: benchId,
            sets: [completedSet(weightKg: 60, reps: 8)], to: workouts)
        let viewModel = makeViewModel()
        let observation = try await activeSession(viewModel, picking: [benchId])
        defer { observation.cancel() }
        try await eventually { firstSet(viewModel)?.hint != nil }
        let setId = try #require(firstSet(viewModel)?.id)
        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "70"))
        viewModel.onEvent(.setTextChanged(setId: setId, field: .reps, text: "0"))

        // Ekranda "0" görünürken ipucundaki 8 kaydedilmez.
        viewModel.onEvent(.completeTapped(setId: setId))
        await viewModel.lastWrite?.value

        #expect(firstSet(viewModel)?.missingFields == [.reps])
        #expect(firstSet(viewModel)?.completed == false)
        #expect(try await storedSet(id: setId) == WorkoutSet(id: setId, position: 0, weightKg: 70))
        #expect(viewModel.inputs[setId]?.reps == "0")
        #expect(restTimer.state == nil)

        viewModel.onEvent(.setTextChanged(setId: setId, field: .reps, text: "6"))
        #expect(firstSet(viewModel)?.missingFields == [])
    }

    @Test func undoingCompletionKeepsTheValues() async throws {
        let viewModel = makeViewModel()
        let observation = try await activeSession(viewModel, picking: [addBenchPress()])
        defer { observation.cancel() }
        let setId = try #require(firstSet(viewModel)?.id)
        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "60"))
        viewModel.onEvent(.setTextChanged(setId: setId, field: .reps, text: "5"))
        viewModel.onEvent(.completeTapped(setId: setId))

        viewModel.onEvent(.completeTapped(setId: setId))
        await viewModel.lastWrite?.value

        #expect(try await storedSet(id: setId) == WorkoutSet(id: setId, position: 0, weightKg: 60, reps: 5))
        #expect(firstSet(viewModel)?.completed == false)
        #expect(viewModel.inputs[setId]?.weight == "60")
        #expect(viewModel.inputs[setId]?.reps == "5")
    }

    @Test func clearingARequiredFieldOfACompletedSetUncompletesIt() async throws {
        let viewModel = makeViewModel()
        let observation = try await activeSession(viewModel, picking: [addBenchPress()])
        defer { observation.cancel() }
        let setId = try #require(firstSet(viewModel)?.id)
        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "60"))
        viewModel.onEvent(.setTextChanged(setId: setId, field: .reps, text: "5"))
        viewModel.onEvent(.completeTapped(setId: setId))

        viewModel.onEvent(.setTextChanged(setId: setId, field: .reps, text: ""))
        await viewModel.lastWrite?.value

        #expect(firstSet(viewModel)?.completed == false)
        #expect(try await storedSet(id: setId) == WorkoutSet(id: setId, position: 0, weightKg: 60))
    }

    @Test func clearingTheOptionalAddedWeightKeepsTheSetCompleted() async throws {
        let pullUpId = try await addLibraryExercise("Pull-up", type: .bodyweightReps, to: exercises)
        let viewModel = makeViewModel()
        let observation = try await activeSession(viewModel, picking: [pullUpId])
        defer { observation.cancel() }
        let setId = try #require(firstSet(viewModel)?.id)
        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "10"))
        viewModel.onEvent(.setTextChanged(setId: setId, field: .reps, text: "8"))
        viewModel.onEvent(.completeTapped(setId: setId))

        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: ""))
        await viewModel.lastWrite?.value

        #expect(firstSet(viewModel)?.completed == true)
        #expect(try await storedSet(id: setId) == WorkoutSet(id: setId, position: 0, reps: 8, completed: true))
    }

}

// MARK: - Yardımcılar

extension ActiveWorkoutViewModelStateTests {

    func makeViewModel(repository: (any WorkoutRepository)? = nil) -> ActiveWorkoutViewModel {
        ActiveWorkoutViewModel(
            repository: repository ?? workouts, clock: clock, restTimer: restTimer,
            locale: Locale(identifier: "en_US"))
    }

    func addBenchPress() async throws -> Int64 {
        try await addLibraryExercise("Bench Press", to: exercises)
    }

    /// Antrenman başlatır, `viewModel`'i gözletir ve seçiciden `exerciseIds`'i ekler; gözlem görevi.
    func activeSession(_ viewModel: ActiveWorkoutViewModel, picking exerciseIds: [Int64]) async throws
        -> Task<Void, Never>
    {
        _ = try await StartWorkout(repository: workouts, clock: clock)()
        let observation = Task { await viewModel.observeActiveWorkout() }
        try await eventually { active(viewModel) != nil }
        viewModel.onEvent(.exercisesPicked(exerciseIds))
        await viewModel.lastWrite?.value
        try await eventually { active(viewModel)?.exercises.count == exerciseIds.count }
        return observation
    }

    /// İlk egzersizin ilk setini 60 kg × 5 ile tamamlar (sayaç başlar).
    func completeFirstSet(_ viewModel: ActiveWorkoutViewModel) throws {
        let setId = try #require(firstSet(viewModel)?.id)
        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "60"))
        viewModel.onEvent(.setTextChanged(setId: setId, field: .reps, text: "5"))
        viewModel.onEvent(.completeTapped(setId: setId))
    }

    func active(_ viewModel: ActiveWorkoutViewModel) -> ActiveWorkoutUi? {
        guard case .active(let workout) = viewModel.uiState.content else { return nil }
        return workout
    }

    func firstSet(_ viewModel: ActiveWorkoutViewModel) -> SetRowUi? {
        active(viewModel)?.exercises.first?.sets.first
    }

    func storedWorkout() async throws -> Workout? {
        try await currentValue(workouts.observeActiveWorkout())
    }

    func storedSet(id: Int64) async throws -> WorkoutSet? {
        try await storedWorkout()?.exercises.flatMap(\.sets).first { $0.id == id }
    }
}
