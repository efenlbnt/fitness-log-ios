import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Kütüphane ViewModel'inde özel egzersiz ekleme/düzenleme, silme vs arşivleme ve yazma hataları (spec §4, §11).
@MainActor
struct ExerciseLibraryEditingTests {
    private let myPressId = ExerciseLibraryFixture.myPressId
    private let libraryCount = ExerciseLibraryFixture.library.count

    // MARK: - Ekle

    @Test func validExerciseIsStoredTrimmedAsCustom() async throws {
        let fixture = try await ExerciseLibraryFixture()
        fixture.openAddEditor(name: "  Cable Fly ")
        fixture.viewModel.onEvent(.editor(.typeChanged(.bodyweightReps)))

        fixture.viewModel.onEvent(.editor(.saveTapped))

        #expect(fixture.state.editor == nil)
        try await eventually { fixture.names.contains("Cable Fly") }
        let added = try #require(try await fixture.storedExercises().first { $0.name == "Cable Fly" })
        #expect(
            added
                == Exercise(
                    id: added.id, name: "Cable Fly", nameTr: nil, muscleGroup: .chest, equipment: .cable,
                    type: .bodyweightReps, isCustom: true))
    }

    @Test func nameOfExactlyMaxLengthIsSavedWhenSurroundingWhitespaceIsTrimmed() async throws {
        let fixture = try await ExerciseLibraryFixture()
        let name = String(repeating: "a", count: exerciseNameMaxLength)
        fixture.openAddEditor(name: "  \(name) ")

        fixture.viewModel.onEvent(.editor(.saveTapped))

        #expect(fixture.state.editor == nil)
        try await eventually { fixture.names.contains(name) }
    }

    @Test func nameLongerThanMaxLengthAfterTrimmingIsTooLongAndNothingIsWritten() async throws {
        let fixture = try await ExerciseLibraryFixture()
        fixture.openAddEditor(name: " " + String(repeating: "a", count: exerciseNameMaxLength + 1) + " ")

        fixture.viewModel.onEvent(.editor(.saveTapped))

        #expect(fixture.state.editor?.nameError == .tooLong)
        #expect(try await fixture.storedExercises().count == libraryCount)
    }

    @Test func whitespaceOnlyNameIsBlank() async throws {
        let fixture = try await ExerciseLibraryFixture()
        fixture.openAddEditor(name: "   ")

        fixture.viewModel.onEvent(.editor(.saveTapped))

        #expect(fixture.state.editor?.nameError == .blank)
        #expect(try await fixture.storedExercises().count == libraryCount)
    }

    @Test(arguments: [
        "GÖĞÜS PRES", "incline dumbbell press", "İNCLİNE DUMBBELL PRESS", " my press ", "IŞIK YÜRÜYÜŞÜ",
        "işık yürüyüşü",
    ])
    func nameOrTurkishNameOfAnotherExerciseIsDuplicate(name: String) async throws {
        let fixture = try await ExerciseLibraryFixture()
        fixture.openAddEditor(name: name)

        fixture.viewModel.onEvent(.editor(.saveTapped))

        #expect(fixture.state.editor?.nameError == .duplicate)
        #expect(try await fixture.storedExercises().count == libraryCount)
    }

    @Test func archivedExercisesNameCanBeReused() async throws {
        let fixture = try await ExerciseLibraryFixture()
        try await useInWorkout(myPressId, store: fixture.store)
        confirmDeletion(of: myPressId, in: fixture)
        try await eventually { fixture.state.message?.kind == .exerciseArchived }
        // Mesaj yazmadan sonra gelir; ad çakışması kontrolünün baktığı liste gözlemden ayrıca güncellenir.
        try await eventually { !fixture.ids.contains(myPressId) }

        fixture.openAddEditor(name: "My Press")
        fixture.viewModel.onEvent(.editor(.saveTapped))

        #expect(fixture.state.editor == nil)
        try await eventually { fixture.names.contains("My Press") }
    }

    @Test func changingEquipmentClearsOnlyTheEquipmentError() async throws {
        let fixture = try await ExerciseLibraryFixture()
        fixture.viewModel.onEvent(.addTapped)
        fixture.viewModel.onEvent(.editor(.saveTapped))

        fixture.viewModel.onEvent(.editor(.equipmentChanged(.cable)))

        #expect(fixture.state.editor?.isEquipmentMissing == false)
        #expect(fixture.state.editor?.isMuscleGroupMissing == true)
        #expect(fixture.state.editor?.nameError == .blank)
    }

    @Test func missingFieldsAreReportedAndChangingNameOrMuscleGroupClearsOnlyItsOwnError() async throws {
        let fixture = try await ExerciseLibraryFixture()
        fixture.viewModel.onEvent(.addTapped)
        fixture.viewModel.onEvent(.editor(.saveTapped))
        #expect(
            fixture.state.editor
                == ExerciseEditorState(
                    mode: .add, nameError: .blank, isMuscleGroupMissing: true, isEquipmentMissing: true))

        fixture.viewModel.onEvent(.editor(.muscleGroupChanged(.core)))
        #expect(fixture.state.editor?.isMuscleGroupMissing == false)
        #expect(fixture.state.editor?.nameError == .blank)

        fixture.viewModel.editorName = "Dead Bug"
        #expect(fixture.state.editor?.nameError == nil)
        #expect(fixture.state.editor?.isEquipmentMissing == true)
    }

    // MARK: - Düzenle

    @Test func editorOpensPrefilledForCustomExerciseAndAddStartsEmpty() async throws {
        let fixture = try await ExerciseLibraryFixture()

        fixture.viewModel.onEvent(.exerciseTapped(id: myPressId))
        #expect(
            fixture.state.editor
                == ExerciseEditorState(
                    mode: .edit(id: myPressId), muscleGroup: .shoulders, equipment: .dumbbell, type: .weightReps))
        #expect(fixture.viewModel.editorName == "My Press")

        fixture.viewModel.onEvent(.editor(.dismissed))
        fixture.viewModel.onEvent(.addTapped)
        #expect(fixture.state.editor == ExerciseEditorState(mode: .add))
        #expect(fixture.viewModel.editorName.isEmpty)
    }

    @Test func editWritesChangesToRepository() async throws {
        let fixture = try await ExerciseLibraryFixture()
        fixture.viewModel.onEvent(.exerciseTapped(id: myPressId))

        fixture.viewModel.editorName = "Arnold Press"
        fixture.viewModel.onEvent(.editor(.equipmentChanged(.kettlebell)))
        fixture.viewModel.onEvent(.editor(.saveTapped))

        #expect(fixture.state.editor == nil)
        try await eventually { fixture.names.contains("Arnold Press") }
        let stored = try await fixture.storedExercises()
        #expect(stored.count == libraryCount)
        #expect(
            stored.first { $0.id == myPressId }
                == Exercise(
                    id: myPressId, name: "Arnold Press", muscleGroup: .shoulders, equipment: .kettlebell,
                    type: .weightReps, isCustom: true))
    }

    @Test func editRejectsAnotherExercisesTurkishName() async throws {
        let fixture = try await ExerciseLibraryFixture()
        fixture.viewModel.onEvent(.exerciseTapped(id: myPressId))

        fixture.viewModel.editorName = "göğüs pres"
        fixture.viewModel.onEvent(.editor(.saveTapped))

        #expect(fixture.state.editor?.nameError == .duplicate)
        #expect(try await fixture.storedExercises().first { $0.id == myPressId }?.name == "My Press")
    }

    @Test func savingOwnUnchangedNameIsNotDuplicate() async throws {
        let fixture = try await ExerciseLibraryFixture()
        fixture.viewModel.onEvent(.exerciseTapped(id: myPressId))

        fixture.viewModel.onEvent(.editor(.saveTapped))

        #expect(fixture.state.editor == nil)
    }

    @Test func builtInExercisesCannotBeEditedOrDeleted() async throws {
        let fixture = try await ExerciseLibraryFixture()
        let builtInId = ExerciseLibraryFixture.benchPressId

        fixture.viewModel.onEvent(.exerciseTapped(id: builtInId))
        fixture.viewModel.onEvent(.deleteRequested(id: builtInId))

        #expect(fixture.state.editor == nil)
        #expect(fixture.state.pendingDeletionId == nil)
    }

    // MARK: - Sil / arşivle

    @Test func unusedCustomExerciseIsDeleted() async throws {
        let fixture = try await ExerciseLibraryFixture()

        fixture.viewModel.onEvent(.deleteRequested(id: myPressId))
        #expect(fixture.state.pendingDeletionId == myPressId)
        fixture.viewModel.onEvent(.deleteConfirmed)
        #expect(fixture.state.pendingDeletionId == nil)

        try await eventually { fixture.state.message != nil }
        let message = try #require(fixture.state.message)
        #expect(message.kind == .exerciseDeleted)
        try await eventually { !fixture.ids.contains(myPressId) }
        #expect(try await !fixture.storedExercises().contains { $0.id == myPressId })

        fixture.viewModel.onEvent(.messageShown(id: message.id))
        #expect(fixture.state.message == nil)
    }

    enum Usage: CaseIterable { case workout, routine }

    @Test(arguments: Usage.allCases)
    func usedCustomExerciseIsArchivedAndKeptForHistory(usage: Usage) async throws {
        let fixture = try await ExerciseLibraryFixture()
        let resolved: () async throws -> Exercise?
        switch usage {
        case .workout:
            let workoutId = try await useInWorkout(myPressId, store: fixture.store)
            resolved = {
                try await firstValue(FakeWorkoutRepository(store: fixture.store).observeWorkout(id: workoutId))??
                    .exercises.first?.exercise
            }
        case .routine:
            let routineId = try await useInRoutine(myPressId, store: fixture.store)
            resolved = {
                try await firstValue(FakeRoutineRepository(store: fixture.store).observeRoutine(id: routineId))??
                    .exercises.first?.exercise
            }
        }

        confirmDeletion(of: myPressId, in: fixture)

        try await eventually { fixture.state.message?.kind == .exerciseArchived }
        try await eventually { !fixture.ids.contains(myPressId) }
        let archived = try #require(try await resolved())
        #expect(archived.id == myPressId)
        #expect(archived.isArchived)
    }

    @Test func sameMessageTwiceGetsNewIds() async throws {
        let fixture = try await ExerciseLibraryFixture()
        confirmDeletion(of: myPressId, in: fixture)
        try await eventually { fixture.state.message != nil }
        let first = try #require(fixture.state.message)
        #expect(first.kind == .exerciseDeleted)
        try await eventually { !fixture.ids.contains(myPressId) }

        fixture.openAddEditor(name: "Sled Push")
        fixture.viewModel.onEvent(.editor(.saveTapped))
        try await eventually { fixture.names.contains("Sled Push") }
        let newId = try #require(fixture.items.first { $0.displayName == "Sled Push" }?.id)

        confirmDeletion(of: newId, in: fixture)
        try await eventually { fixture.state.message?.id != first.id }
        #expect(fixture.state.message?.kind == .exerciseDeleted)

        // Eski mesajın "gösterildi" bildirimi yenisini silmez.
        fixture.viewModel.onEvent(.messageShown(id: first.id))
        #expect(fixture.state.message != nil)
    }

    @Test func cancellingDeletionDoesNothing() async throws {
        let fixture = try await ExerciseLibraryFixture()
        fixture.viewModel.onEvent(.deleteRequested(id: myPressId))

        fixture.viewModel.onEvent(.deleteCancelled)
        fixture.viewModel.onEvent(.deleteConfirmed)

        #expect(fixture.state.pendingDeletionId == nil)
        #expect(fixture.state.message == nil)
        #expect(fixture.ids.contains(myPressId))
        #expect(try await fixture.storedExercises().count == libraryCount)
    }

    // MARK: - Yazma hataları (spec §11)

    @Test func failedAddShowsGenericError() async throws {
        let fixture = try await ExerciseLibraryFixture { FailingWritesRepository(base: $0) }
        fixture.openAddEditor(name: "Cable Fly")

        fixture.viewModel.onEvent(.editor(.saveTapped))

        #expect(fixture.state.editor == nil)
        try await eventually { fixture.state.message?.kind == .genericError }
        #expect(try await fixture.storedExercises().count == libraryCount)
    }

    @Test func failedUpdateShowsGenericError() async throws {
        let fixture = try await ExerciseLibraryFixture { FailingWritesRepository(base: $0) }
        fixture.viewModel.onEvent(.exerciseTapped(id: myPressId))
        fixture.viewModel.editorName = "Arnold Press"

        fixture.viewModel.onEvent(.editor(.saveTapped))

        try await eventually { fixture.state.message?.kind == .genericError }
        #expect(try await fixture.storedExercises().first { $0.id == myPressId }?.name == "My Press")
    }

    @Test func failedDeleteShowsGenericError() async throws {
        let fixture = try await ExerciseLibraryFixture { FailingWritesRepository(base: $0) }

        confirmDeletion(of: myPressId, in: fixture)

        try await eventually { fixture.state.message?.kind == .genericError }
        #expect(fixture.ids.contains(myPressId))
        #expect(try await fixture.storedExercises().contains { $0.id == myPressId })
    }

    // MARK: - Gözlem

    @Test(.timeLimit(.minutes(1)))
    func observationEndsWhenItsTaskIsCancelled() async throws {
        let fixture = try await ExerciseLibraryFixture()

        fixture.observation.cancel()

        // Gözlem asılı kalsaydı bu bekleme zaman sınırına takılırdı.
        await fixture.observation.value
    }

    // MARK: - Yardımcılar

    private func confirmDeletion(of id: Int64, in fixture: ExerciseLibraryFixture) {
        fixture.viewModel.onEvent(.deleteRequested(id: id))
        fixture.viewModel.onEvent(.deleteConfirmed)
    }

    @discardableResult
    private func useInWorkout(_ exerciseId: Int64, store: InMemoryStore) async throws -> Int64 {
        let workouts = FakeWorkoutRepository(store: store)
        let workoutId = try await workouts.createWorkout(startedAt: Date(timeIntervalSince1970: 0), name: nil)
        _ = try await workouts.addExercise(workoutId: workoutId, exerciseId: exerciseId, targetReps: nil, restSec: nil)
        return workoutId
    }

    private func useInRoutine(_ exerciseId: Int64, store: InMemoryStore) async throws -> Int64 {
        // Fake id'leri dizi sırasıyla verir.
        var exercise = ExerciseLibraryFixture.library[Int(exerciseId) - 1]
        exercise.id = exerciseId
        return try await FakeRoutineRepository(store: store).saveRoutine(
            Routine(name: "Push", exercises: [RoutineExercise(exercise: exercise, position: 0, targetSets: 3)]))
    }
}

/// Okumayı fake'e bırakan, her yazmada hata fırlatan repository (fake'te hata enjeksiyonu yok).
private struct FailingWritesRepository: ExerciseRepository {
    struct WriteError: Error {}

    let base: FakeExerciseRepository

    func observeExercises() -> any AsyncSequence<[Exercise], any Error> & Sendable {
        base.observeExercises()
    }

    func addExercise(_ exercise: Exercise) async throws -> Int64 {
        throw WriteError()
    }

    func updateExercise(_ exercise: Exercise) async throws {
        throw WriteError()
    }

    func deleteOrArchive(id: Int64) async throws -> ExerciseRemoval {
        throw WriteError()
    }
}
