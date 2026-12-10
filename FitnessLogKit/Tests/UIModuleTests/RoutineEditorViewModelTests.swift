import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Rutin editörü: egzersiz ekleme, sıralama, değer aralıkları, kaydetme ve kaydedilmemiş değişiklik onayı.
@MainActor
struct RoutineEditorViewModelTests {
    private let store = InMemoryStore()
    private let exercises: FakeExerciseRepository
    private let routines: FakeRoutineRepository

    init() {
        exercises = FakeExerciseRepository(store: store)
        routines = FakeRoutineRepository(store: store)
    }

    private func makeViewModel(routineId: Int64? = nil) -> RoutineEditorViewModel {
        RoutineEditorViewModel(
            routineId: routineId, routineRepository: routines, exerciseRepository: exercises,
            locale: Locale(identifier: "en_US"))
    }

    /// Kütüphaneye Bench Press, Squat ve Plank (DURATION) ekler; id'leri bu sırayla.
    private func addLibrary() async throws -> [Int64] {
        [
            try await addLibraryExercise("Bench Press", to: exercises),
            try await addLibraryExercise("Squat", to: exercises),
            try await addLibraryExercise("Plank", type: .duration, to: exercises),
        ]
    }

    private func pick(_ ids: [Int64], into viewModel: RoutineEditorViewModel) async {
        viewModel.onEvent(.addExercisesTapped)
        viewModel.onEvent(.exercisesPicked(ids))
        await viewModel.lastTask?.value
    }

    private func savedRoutines() async throws -> [Routine] {
        try #require(try await firstValue(routines.observeRoutines()))
    }

    // MARK: - Ekleme

    @Test func pickedExercisesAreAppendedInPickOrderWithDefaultSets() async throws {
        let ids = try await addLibrary()
        let viewModel = makeViewModel()

        await pick([ids[2], ids[0]], into: viewModel)
        await pick([ids[0]], into: viewModel)

        let rows = viewModel.uiState.rows
        #expect(rows.map(\.name) == ["Plank", "Bench Press", "Bench Press"])
        #expect(rows.allSatisfy { $0.targetSets == RoutineLimits.defaultTargetSets })
        #expect(rows.map(\.showsReps) == [false, true, true])
        #expect(Set(rows.map(\.id)).count == 3)
        #expect(viewModel.uiState.isPickerPresented == false)
    }

    // MARK: - Sıralama

    @Test func dragAndDropAndMoveActionsReorderRows() async throws {
        let ids = try await addLibrary()
        let viewModel = makeViewModel()
        await pick(ids, into: viewModel)
        let rowIds = viewModel.uiState.rows.map(\.id)

        // İlk satırı en sona sürükle (`List.onMove` hedefi taşımadan önceki indekstir).
        viewModel.onEvent(.rowsMoved(from: [0], destination: 3))
        #expect(viewModel.uiState.rows.map(\.name) == ["Squat", "Plank", "Bench Press"])

        viewModel.onEvent(.moveUpTapped(rowId: rowIds[0]))
        #expect(viewModel.uiState.rows.map(\.name) == ["Squat", "Bench Press", "Plank"])

        viewModel.onEvent(.moveDownTapped(rowId: rowIds[1]))
        #expect(viewModel.uiState.rows.map(\.name) == ["Bench Press", "Squat", "Plank"])

        // Uçlarda no-op.
        viewModel.onEvent(.moveUpTapped(rowId: rowIds[0]))
        viewModel.onEvent(.moveDownTapped(rowId: rowIds[2]))
        #expect(viewModel.uiState.rows.map(\.name) == ["Bench Press", "Squat", "Plank"])
    }

    @Test func savedRoutineKeepsTheShownOrder() async throws {
        let ids = try await addLibrary()
        let viewModel = makeViewModel()
        await pick(ids, into: viewModel)
        viewModel.name = "Full Body"
        viewModel.onEvent(.rowsMoved(from: [2], destination: 0))

        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        let routine = try #require(try await savedRoutines().first)
        #expect(routine.exercises.map(\.exercise.name) == ["Plank", "Bench Press", "Squat"])
        #expect(routine.exercises.map(\.position) == [0, 1, 2])
    }

    // MARK: - Aralıklar

    /// Aralık Stepper'dadır; ViewModel'e aralık dışı değer gelse de domain kaydederken sıkıştırır.
    @Test func targetSetsAreCoercedWhenSaved() async throws {
        let ids = try await addLibrary()
        let viewModel = makeViewModel()
        await pick([ids[0], ids[1]], into: viewModel)
        viewModel.name = "Legs"
        let rows = viewModel.uiState.rows
        viewModel.onEvent(.targetSetsChanged(rowId: rows[0].id, targetSets: 0))
        viewModel.onEvent(.targetSetsChanged(rowId: rows[1].id, targetSets: 11))

        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        #expect(try await savedRoutines().first?.exercises.map(\.targetSets) == [1, 10])
    }

    @Test(arguments: [
        ("", true), ("1", true), ("100", true), ("0", false), ("101", false),
    ])
    func repsRange(text: String, isValid: Bool) async throws {
        let ids = try await addLibrary()
        let viewModel = makeViewModel()
        await pick([ids[0]], into: viewModel)
        let rowId = try #require(viewModel.uiState.rows.first?.id)

        viewModel.onEvent(.repsChanged(rowId: rowId, text: text))

        #expect(viewModel.uiState.rows.first?.isRepsValid == isValid)
    }

    @Test(arguments: [
        ("", true), ("0", true), ("600", true), ("601", false),
    ])
    func restRange(text: String, isValid: Bool) async throws {
        let ids = try await addLibrary()
        let viewModel = makeViewModel()
        await pick([ids[0]], into: viewModel)
        let rowId = try #require(viewModel.uiState.rows.first?.id)

        viewModel.onEvent(.restChanged(rowId: rowId, text: text))

        #expect(viewModel.uiState.rows.first?.isRestValid == isValid)
    }

    @Test func outOfRangeValueBlocksSaving() async throws {
        let ids = try await addLibrary()
        let viewModel = makeViewModel()
        await pick([ids[0]], into: viewModel)
        viewModel.name = "Push"
        let rowId = try #require(viewModel.uiState.rows.first?.id)
        viewModel.onEvent(.restChanged(rowId: rowId, text: "601"))

        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        #expect(try await savedRoutines().isEmpty)
        #expect(viewModel.uiState.isClosed == false)
    }

    // MARK: - Kaydetme

    @Test func savingWritesValuesAndCloses() async throws {
        let ids = try await addLibrary()
        let viewModel = makeViewModel()
        await pick([ids[0], ids[2]], into: viewModel)
        let rows = viewModel.uiState.rows
        viewModel.name = "  Push Day  "
        viewModel.onEvent(.targetSetsChanged(rowId: rows[0].id, targetSets: 5))
        viewModel.onEvent(.repsChanged(rowId: rows[0].id, text: "8"))
        viewModel.onEvent(.restChanged(rowId: rows[1].id, text: "0"))

        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        let routine = try #require(try await savedRoutines().first)
        #expect(routine.name == "Push Day")
        #expect(routine.exercises.map(\.targetSets) == [5, 3])
        #expect(routine.exercises.map(\.targetReps) == [8, nil])
        #expect(routine.exercises.map(\.restSec) == [nil, 0])
        #expect(viewModel.uiState.isClosed)
    }

    @Test func invalidNameAndNoExercisesShowErrorsUntilFixed() async throws {
        let ids = try await addLibrary()
        let viewModel = makeViewModel()

        viewModel.onEvent(.saveTapped)
        #expect(viewModel.uiState.nameError == .empty)
        #expect(viewModel.uiState.showsNoExercisesError)

        viewModel.name = String(repeating: "a", count: RoutineLimits.nameMaxLength + 1)
        #expect(viewModel.uiState.nameError == nil)
        viewModel.onEvent(.saveTapped)
        #expect(viewModel.uiState.nameError == .tooLong)

        await pick([ids[0]], into: viewModel)
        #expect(viewModel.uiState.showsNoExercisesError == false)
        #expect(try await savedRoutines().isEmpty)
    }

    @Test func editingLoadsAndReplacesTheRoutine() async throws {
        let ids = try await addLibrary()
        let library = try #require(try await firstValue(exercises.observeExercises()))
        let bench = try #require(library.first { $0.id == ids[0] })
        let plank = try #require(library.first { $0.id == ids[2] })
        let routineId = try await routines.saveRoutine(
            Routine(
                name: "Push",
                exercises: [
                    RoutineExercise(exercise: bench, position: 0, targetSets: 4, targetReps: 10, restSec: 120),
                    RoutineExercise(exercise: plank, position: 1, targetSets: 2),
                ]))
        let viewModel = makeViewModel(routineId: routineId)
        #expect(viewModel.uiState.isLoading)

        await viewModel.load()

        #expect(viewModel.name == "Push")
        let rows = viewModel.uiState.rows
        #expect(rows.map(\.name) == ["Bench Press", "Plank"])
        #expect(rows.map(\.targetSets) == [4, 2])
        #expect(rows.map(\.reps) == ["10", ""])
        #expect(rows.map(\.rest) == ["120", ""])

        viewModel.onEvent(.rowRemoved(rowId: rows[1].id))
        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        let saved = try await savedRoutines()
        #expect(saved.map(\.id) == [routineId])
        #expect(saved.first?.exercises.map(\.exercise.name) == ["Bench Press"])
    }

    @Test func missingRoutineCannotBeSaved() async throws {
        let viewModel = makeViewModel(routineId: 42)

        await viewModel.load()
        viewModel.onEvent(.saveTapped)

        #expect(viewModel.uiState.isMissing)
        #expect(viewModel.uiState.isLoading == false)
        #expect(viewModel.uiState.isSaving == false)
    }

    // MARK: - Kaydedilmemiş değişiklik

    @Test func backWithoutChangesClosesRightAway() async throws {
        let viewModel = makeViewModel()

        viewModel.onEvent(.backTapped)

        #expect(viewModel.uiState.isClosed)
        #expect(viewModel.uiState.isDiscardDialogPresented == false)
    }

    @Test func backWithChangesAsksAndDiscardCloses() async throws {
        let viewModel = makeViewModel()
        viewModel.name = "Legs"
        #expect(viewModel.hasUnsavedChanges)

        viewModel.onEvent(.backTapped)
        #expect(viewModel.uiState.isDiscardDialogPresented)
        #expect(viewModel.uiState.isClosed == false)

        viewModel.onEvent(.discardCancelled)
        #expect(viewModel.uiState.isDiscardDialogPresented == false)
        #expect(viewModel.uiState.isClosed == false)

        viewModel.onEvent(.backTapped)
        viewModel.onEvent(.discardConfirmed)
        #expect(viewModel.uiState.isClosed)
    }

    @Test func loadedRoutineIsUnchangedUntilEditedAndAgainWhenReverted() async throws {
        let ids = try await addLibrary()
        let library = try #require(try await firstValue(exercises.observeExercises()))
        let bench = try #require(library.first { $0.id == ids[0] })
        let routineId = try await routines.saveRoutine(
            Routine(name: "Push", exercises: [RoutineExercise(exercise: bench, position: 0, targetSets: 3)]))
        let viewModel = makeViewModel(routineId: routineId)
        await viewModel.load()
        #expect(viewModel.hasUnsavedChanges == false)
        let rowId = try #require(viewModel.uiState.rows.first?.id)

        viewModel.onEvent(.targetSetsChanged(rowId: rowId, targetSets: 4))
        #expect(viewModel.hasUnsavedChanges)

        viewModel.onEvent(.targetSetsChanged(rowId: rowId, targetSets: 3))
        #expect(viewModel.hasUnsavedChanges == false)
        viewModel.onEvent(.backTapped)
        #expect(viewModel.uiState.isClosed)
    }
}
