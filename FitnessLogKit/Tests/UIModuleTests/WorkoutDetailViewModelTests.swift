import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Gözlenen detay ViewModel'i; gözlem test sonunda iptal edilir.
@MainActor
private struct LoadedDetail {
    let viewModel: WorkoutDetailViewModel
    let workoutId: Int64
    let observation: Task<Void, Never>
}

/// Antrenman detayı: görüntüleme, silme isteği, rutin olarak kaydetme ve düzenleme.
@MainActor
struct WorkoutDetailViewModelTests {
    private let store = InMemoryStore()
    private let exercises: FakeExerciseRepository
    private let workouts: FakeWorkoutRepository
    private let routines: FakeRoutineRepository
    private let stub: StubWorkoutRepository

    init() {
        exercises = FakeExerciseRepository(store: store)
        workouts = FakeWorkoutRepository(store: store)
        routines = FakeRoutineRepository(store: store)
        stub = StubWorkoutRepository(base: workouts)
    }

    /// "Push": Bench Press 100×5 + 61.23496995×8 ve Plank 60 sn; gözlenen ViewModel ve antrenman id'si.
    private func makeLoadedViewModel() async throws -> LoadedDetail {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let plankId = try await addLibraryExercise("Plank", type: .duration, to: exercises)
        let id = try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 12, 3, hour: 18), exerciseId: benchId,
            sets: [completedSet(weightKg: 100, reps: 5), completedSet(weightKg: 61.234_969_95, reps: 8)],
            to: workouts)
        let plankRow = try await workouts.addExercise(workoutId: id, exerciseId: plankId, targetReps: nil, restSec: nil)
        _ = try await workouts.addSet(workoutExerciseId: plankRow, set: completedSet(durationSec: 60))
        let viewModel = WorkoutDetailViewModel(
            workoutId: id, workoutRepository: stub, routineRepository: routines, locale: Locale(identifier: "en"))
        let observation = Task { await viewModel.observeWorkout() }
        try await eventually {
            if case .loaded(let workout) = viewModel.uiState.content { workout.exercises.count == 2 } else { false }
        }
        return LoadedDetail(viewModel: viewModel, workoutId: id, observation: observation)
    }

    private func stored(_ id: Int64) async throws -> Workout? {
        try await currentValue(workouts.observeWorkout(id: id))
    }

    @Test func showsTheWorkoutWithVolumeAndDuration() async throws {
        let loaded = try await makeLoadedViewModel()
        let viewModel = loaded.viewModel
        let observation = loaded.observation
        defer { observation.cancel() }

        guard case .loaded(let workout) = viewModel.uiState.content else { throw CancellationError() }
        #expect(workout.exercises.map(\.name) == ["Bench Press", "Plank"])
        #expect(abs(workout.volumeKg - (500 + 61.234_969_95 * 8)) < 0.000_001)
        #expect(workout.duration == 3_600)
    }

    @Test func aMissingWorkoutIsNotFound() async throws {
        let viewModel = WorkoutDetailViewModel(workoutId: 9, workoutRepository: stub, routineRepository: routines)
        let observation = Task { await viewModel.observeWorkout() }
        defer { observation.cancel() }

        try await eventually { viewModel.uiState.content == .notFound }
    }

    @Test func deleteFromTheMenuIsOnlyRequestedNotDone() async throws {
        let loaded = try await makeLoadedViewModel()
        let viewModel = loaded.viewModel
        let observation = loaded.observation
        let id = loaded.workoutId
        defer { observation.cancel() }

        viewModel.onEvent(.deleteTapped)

        #expect(viewModel.uiState.dialog == nil)
        #expect(viewModel.uiState.isDeletionRequested)
        #expect(try await stored(id) != nil)
    }

    @Test func afterTheDeleteRequestTheLastContentStaysWhileLeaving() async throws {
        let loaded = try await makeLoadedViewModel()
        let viewModel = loaded.viewModel
        defer { loaded.observation.cancel() }
        let other = WorkoutDetailViewModel(
            workoutId: loaded.workoutId, workoutRepository: workouts, routineRepository: routines)
        let otherObservation = Task { await other.observeWorkout() }
        defer { otherObservation.cancel() }
        try await eventually { other.uiState.content != .loading }

        viewModel.onEvent(.deleteTapped)
        try await workouts.deleteWorkout(id: loaded.workoutId)  // Geçmiş'in silmesi.

        // Aynı değişikliği gözleyen istek yapmamış ekran "bulunamadı"ya geçer; istek yapan son içerikte kalır.
        try await eventually { other.uiState.content == .notFound }
        await Task.yield()
        guard case .loaded = viewModel.uiState.content else {
            Issue.record("İçerik \(viewModel.uiState.content)")
            return
        }
    }

    @Test func savesTheWorkoutAsARoutineAfterValidatingTheName() async throws {
        let loaded = try await makeLoadedViewModel()
        let viewModel = loaded.viewModel
        let observation = loaded.observation
        defer { observation.cancel() }

        viewModel.onEvent(.saveAsRoutineTapped)
        viewModel.routineName = "  "
        viewModel.onEvent(.saveAsRoutineConfirmed)
        #expect(viewModel.uiState.saveAsRoutine?.nameError == .empty)
        viewModel.routineName = "Push"
        #expect(viewModel.uiState.saveAsRoutine?.nameError == nil)
        viewModel.onEvent(.saveAsRoutineConfirmed)
        #expect(viewModel.uiState.saveAsRoutine == nil)
        await viewModel.lastTask?.value

        #expect(viewModel.uiState.message?.kind == .routineSaved)
        let saved = try #require(try await firstValue(routines.observeRoutines()))
        #expect(saved.map(\.name) == ["Push"])
    }

    @Test func editsAreNotWrittenUntilSaved() async throws {
        let loaded = try await makeLoadedViewModel()
        let viewModel = loaded.viewModel
        let observation = loaded.observation
        let id = loaded.workoutId
        defer { observation.cancel() }
        let original = try #require(try await stored(id))
        let edit = try startEditing(viewModel)
        let benchSets = edit.exercises[0].sets

        viewModel.onEvent(.nameChanged("  Heavy day "))
        viewModel.onEvent(.noteChanged("Felt good"))
        viewModel.onEvent(.setTextChanged(setId: benchSets[0].id, field: .reps, text: "6"))
        viewModel.onEvent(.addSetTapped(workoutExerciseId: edit.exercises[0].id))
        let added = try #require(viewModel.uiState.edit?.exercises[0].sets.last)
        viewModel.onEvent(.setTextChanged(setId: added.id, field: .weight, text: "70,5"))
        viewModel.onEvent(.setTextChanged(setId: added.id, field: .reps, text: "10"))
        viewModel.onEvent(.removeExerciseTapped(workoutExerciseId: edit.exercises[1].id))
        #expect(try await stored(id) == original)

        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        #expect(viewModel.uiState.edit == nil)
        let saved = try #require(try await stored(id))
        #expect(saved.name == "Heavy day")
        #expect(saved.note == "Felt good")
        #expect(saved.exercises.count == 1)
        let sets = saved.exercises[0].sets
        #expect(sets.map(\.reps) == [6, 8, 10])
        #expect(sets.map(\.weightKg) == [100, 61.234_969_95, 70.5])  // Saklanan ağırlık kaymaz.
        #expect(sets.map(\.position) == [0, 1, 2])
        #expect(sets.allSatisfy { $0.completed })
    }

    @Test func savingWithoutChangesJustLeavesEditMode() async throws {
        let loaded = try await makeLoadedViewModel()
        let viewModel = loaded.viewModel
        let observation = loaded.observation
        let id = loaded.workoutId
        defer { observation.cancel() }
        let original = try #require(try await stored(id))
        _ = try startEditing(viewModel)
        stub.setFailsWrites(true)  // Bir yazma denenirse hata mesajı görünürdü.

        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        #expect(viewModel.uiState.edit == nil)
        #expect(viewModel.uiState.message == nil)
        #expect(try await stored(id) == original)
    }

    @Test func missingValuesAreMarkedAndNothingIsSaved() async throws {
        let loaded = try await makeLoadedViewModel()
        let viewModel = loaded.viewModel
        let observation = loaded.observation
        let id = loaded.workoutId
        defer { observation.cancel() }
        let original = try #require(try await stored(id))
        let edit = try startEditing(viewModel)
        viewModel.onEvent(.addSetTapped(workoutExerciseId: edit.exercises[0].id))
        viewModel.onEvent(.setTextChanged(setId: edit.exercises[1].sets[0].id, field: .duration, text: ""))

        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        let marked = try #require(viewModel.uiState.edit)
        #expect(marked.exercises[0].sets.map(\.missingFields) == [[], [], [.weight, .reps]])
        #expect(marked.exercises[1].sets.map(\.missingFields) == [[.duration]])
        #expect(!marked.isSaving)
        #expect(viewModel.uiState.message?.kind == .missingValues)
        #expect(try await stored(id) == original)

        // Düzenlenen alanın hatası kalkar.
        let addedId = marked.exercises[0].sets[2].id
        viewModel.onEvent(.setTextChanged(setId: addedId, field: .weight, text: "50"))
        #expect(viewModel.uiState.edit?.exercises[0].sets[2].missingFields == [.reps])
    }

    @Test func noSetsLeftOffersDeletingTheWorkout() async throws {
        let loaded = try await makeLoadedViewModel()
        let viewModel = loaded.viewModel
        let observation = loaded.observation
        let id = loaded.workoutId
        defer { observation.cancel() }
        let original = try #require(try await stored(id))
        let edit = try startEditing(viewModel)
        for set in edit.exercises.flatMap(\.sets) {
            viewModel.onEvent(.deleteSetTapped(setId: set.id))
        }

        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        #expect(viewModel.uiState.dialog == .noSets)
        #expect(try await stored(id) == original)
        viewModel.onEvent(.deleteConfirmed)
        #expect(viewModel.uiState.isDeletionRequested)
        #expect(viewModel.uiState.edit == nil)
        #expect(try await stored(id) == original)  // Silmeyi Geçmiş yapar.
    }

    @Test func cancellingAsksOnlyWhenThereAreChanges() async throws {
        let loaded = try await makeLoadedViewModel()
        let viewModel = loaded.viewModel
        let observation = loaded.observation
        let id = loaded.workoutId
        defer { observation.cancel() }
        let original = try #require(try await stored(id))
        _ = try startEditing(viewModel)

        viewModel.onEvent(.cancelTapped)
        #expect(viewModel.uiState.edit == nil)
        #expect(viewModel.uiState.dialog == nil)

        let edit = try startEditing(viewModel)
        viewModel.onEvent(.deleteSetTapped(setId: edit.exercises[0].sets[0].id))
        viewModel.onEvent(.cancelTapped)
        #expect(viewModel.uiState.dialog == .discardChanges)
        viewModel.onEvent(.dialogDismissed)
        #expect(viewModel.uiState.edit?.exercises[0].sets.count == 1)

        viewModel.onEvent(.cancelTapped)
        viewModel.onEvent(.discardConfirmed)
        #expect(viewModel.uiState.edit == nil)
        #expect(viewModel.uiState.dialog == nil)
        #expect(try await stored(id) == original)
    }

    @Test func aFailedSaveKeepsEditingWithTheGenericError() async throws {
        let loaded = try await makeLoadedViewModel()
        let viewModel = loaded.viewModel
        let observation = loaded.observation
        let id = loaded.workoutId
        defer { observation.cancel() }
        let original = try #require(try await stored(id))
        let edit = try startEditing(viewModel)
        viewModel.onEvent(.setTextChanged(setId: edit.exercises[0].sets[0].id, field: .reps, text: "3"))
        stub.setFailsWrites(true)

        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        #expect(viewModel.uiState.message?.kind == .genericError)
        #expect(viewModel.uiState.edit?.isSaving == false)
        #expect(viewModel.inputs[edit.exercises[0].sets[0].id]?.reps == "3")
        #expect(try await stored(id) == original)
    }

    @Test func nameAndNoteAreCutAtTheirLimits() async throws {
        let loaded = try await makeLoadedViewModel()
        let viewModel = loaded.viewModel
        let observation = loaded.observation
        defer { observation.cancel() }
        _ = try startEditing(viewModel)

        viewModel.onEvent(.nameChanged(String(repeating: "a", count: 60)))
        viewModel.onEvent(.noteChanged(String(repeating: "b", count: 600)))

        #expect(viewModel.name.count == WorkoutTextLimits.nameMaxLength)
        #expect(viewModel.note.count == WorkoutTextLimits.noteMaxLength)
    }

    /// Düzenlemeyi başlatır; alanlar kayıtlı değerlerle dolar.
    private func startEditing(_ viewModel: WorkoutDetailViewModel) throws -> WorkoutEditUi {
        viewModel.onEvent(.editTapped)
        let edit = try #require(viewModel.uiState.edit)
        #expect(viewModel.inputs[edit.exercises[0].sets[1].id]?.weight == "61.23")
        return edit
    }
}
