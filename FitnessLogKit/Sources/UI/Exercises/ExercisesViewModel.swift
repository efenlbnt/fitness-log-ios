import Domain
import Foundation
import Observation

/// Egzersiz kütüphanesi ekranının ViewModel'i.
@MainActor
@Observable
final class ExercisesViewModel {
    /// Arama metni; `.searchable`'a doğrudan bağlanır ve senkron tutulur (asenkron akıştan geri beslenmez).
    var query = ""

    /// Editördeki ad alanı; doğrudan `TextField`'a bağlanır ve senkron tutulur (spec §11). Giriş filtresi yok:
    /// uzunluk kaydederken doğrulanır. Değer değişince yalnızca ad hatası temizlenir.
    var editorName = "" {
        didSet {
            if editorName != oldValue { editor?.nameError = nil }
        }
    }

    private var exercises: [Exercise]?
    private var selectedMuscleGroup: MuscleGroup?
    private var editor: ExerciseEditorState?
    private var pendingDeletionId: Int64?
    private var message: ExercisesMessage?
    private var nextMessageId = 0

    private let repository: any ExerciseRepository
    private let locale: Locale

    init(repository: any ExerciseRepository, locale: Locale = .current) {
        self.repository = repository
        self.locale = locale
    }

    var uiState: ExercisesUiState {
        ExercisesUiState(
            selectedMuscleGroup: selectedMuscleGroup,
            content: content,
            editor: editor,
            pendingDeletionId: pendingDeletionId,
            message: message
        )
    }

    func onEvent(_ event: ExercisesUiEvent) {
        switch event {
        case .muscleGroupTapped(let group):
            selectedMuscleGroup = selectedMuscleGroup == group ? nil : group
        case .addTapped:
            openEditor(ExerciseEditorState(mode: .add), name: "")
        case .exerciseTapped(let id):
            openEditor(id: id)
        case .editor(let event):
            onEditorEvent(event)
        case .deleteRequested(let id):
            pendingDeletionId = customExercise(id: id)?.id
        case .deleteConfirmed:
            delete()
        case .deleteCancelled:
            pendingDeletionId = nil
        case .messageShown(let id):
            message = message?.id == id ? nil : message
        }
    }

    /// Kütüphaneyi izler; çağıran görev iptal edilince döner (görünümün `.task`'ında çağrılır).
    func observeExercises() async {
        do {
            for try await exercises in repository.observeExercises() {
                self.exercises = exercises
            }
        } catch {
            // Okuma hatası: liste son gelen değerde kalır.
        }
    }

    private func customExercise(id: Int64) -> Exercise? {
        exercises?.first { $0.id == id && $0.isCustom }
    }

    private func onEditorEvent(_ event: ExerciseEditorEvent) {
        switch event {
        case .muscleGroupChanged(let group):
            editor?.muscleGroup = group
            editor?.isMuscleGroupMissing = false
        case .equipmentChanged(let equipment):
            editor?.equipment = equipment
            editor?.isEquipmentMissing = false
        case .typeChanged(let type):
            editor?.type = type
        case .saveTapped:
            save()
        case .dismissed:
            editor = nil
        }
    }

    /// Yalnızca özel egzersizler düzenlenir.
    private func openEditor(id: Int64) {
        guard let exercise = customExercise(id: id) else { return }
        openEditor(
            ExerciseEditorState(
                mode: .edit(id: id),
                muscleGroup: exercise.muscleGroup,
                equipment: exercise.equipment,
                type: exercise.type
            ),
            name: exercise.name
        )
    }

    private func openEditor(_ state: ExerciseEditorState, name: String) {
        editorName = name
        editor = state
    }

    private func save() {
        guard var form = editor else { return }
        let editedId: Int64? = if case .edit(let id) = form.mode { id } else { nil }
        let name = editorName.trimmingCharacters(in: .whitespacesAndNewlines)
        form.nameError = nameError(name, editedId: editedId)
        form.isMuscleGroupMissing = form.muscleGroup == nil
        form.isEquipmentMissing = form.equipment == nil
        guard form.nameError == nil, let muscleGroup = form.muscleGroup, let equipment = form.equipment else {
            editor = form
            return
        }
        let exercise = Exercise(
            id: editedId ?? 0,
            name: name,
            muscleGroup: muscleGroup,
            equipment: equipment,
            type: form.type,
            isCustom: true
        )
        // Önce kapat: yazma sürerken ikinci dokunuş iki kez kaydedemesin.
        editor = nil
        Task {
            do {
                if editedId == nil {
                    _ = try await repository.addExercise(exercise)
                } else {
                    try await repository.updateExercise(exercise)
                }
            } catch {
                showMessage(.genericError)
            }
        }
    }

    /// Spec §4: boş değil, en fazla `exerciseNameMaxLength`, kütüphanedeki (arşivlenmemiş) başka bir egzersizin
    /// `name`/`nameTr`'siyle aynı değil (büyük/küçük harf ve Türkçe I duyarsız). `name` kırpılmış olmalı.
    private func nameError(_ name: String, editedId: Int64?) -> ExerciseNameError? {
        if name.isEmpty { return .blank }
        if name.count > exerciseNameMaxLength { return .tooLong }
        let normalized = name.normalizedForSearch()
        let isDuplicate = (exercises ?? []).contains { other in
            other.id != editedId
                && (other.name.normalizedForSearch() == normalized
                    || other.nameTr?.normalizedForSearch() == normalized)
        }
        return isDuplicate ? .duplicate : nil
    }

    private func delete() {
        guard let id = pendingDeletionId else { return }
        pendingDeletionId = nil
        Task {
            do {
                switch try await repository.deleteOrArchive(id: id) {
                case .deleted: showMessage(.exerciseDeleted)
                case .archived: showMessage(.exerciseArchived)
                }
            } catch {
                showMessage(.genericError)
            }
        }
    }

    private func showMessage(_ kind: ExercisesMessage.Kind) {
        message = ExercisesMessage(kind: kind, id: nextMessageId)
        nextMessageId += 1
    }

    private var content: ExercisesUiState.Content {
        guard let exercises else { return .loading }
        guard !exercises.isEmpty else { return .emptyLibrary }
        let sections = exerciseSections(exercises, query: query, muscleGroup: selectedMuscleGroup, locale: locale)
        return sections.isEmpty ? .noResults : .sections(sections)
    }
}
