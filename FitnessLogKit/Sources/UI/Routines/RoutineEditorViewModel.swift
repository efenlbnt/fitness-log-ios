import Domain
import Foundation
import Observation

/// Rutin oluşturur veya düzenler. Kaydedilene kadar hiçbir şey yazılmaz.
///
/// Ad (`name`) ve satır metinleri `onEvent` içinde senkron güncellenir (spec §11); giriş filtresi yok, aralıklar
/// kaydederken doğrulanır (hatalı alan kırmızı gösterilir ve kaydetmeyi engeller).
@MainActor
@Observable
final class RoutineEditorViewModel {
    /// Ad alanı; doğrudan `TextField`'a bağlanır. Değer değişince yalnızca ad hatası temizlenir.
    var name = "" {
        didSet {
            if name != oldValue { nameError = nil }
        }
    }

    private var rows: [Row] = []
    private var isLoading: Bool
    private var isMissing = false
    private var loadFailed = false
    /// Süren egzersiz ekleme sayısı; sürerken kaydetme ve kapatma işlenmez (eklenen egzersiz kaybolmasın).
    private var pendingAdds = 0
    private var nameError: RoutineNameError?
    private var showsNoExercisesError = false
    private var isDiscardDialogPresented = false
    private var isPickerPresented = false
    private var isSaving = false
    private var isClosed = false
    private var errorMessageId: Int?
    private var nextMessageId = 0
    private var nextRowId = 0
    /// Son yüklenen (veya yeni rutinde boş) ad ve satırlar: kaydedilmemiş değişikliği bulmak için.
    private var savedName = ""
    private var savedRows: [Row] = []

    /// Son başlatılan iş (egzersiz ekleme, kaydetme); testler bekleyebilsin diye okunabilir.
    @ObservationIgnored private(set) var lastTask: Task<Void, Never>?
    @ObservationIgnored private var hasStartedLoading = false

    private let routineId: Int64?
    private let routineRepository: any RoutineRepository
    private let exerciseRepository: any ExerciseRepository
    private let locale: Locale

    init(
        routineId: Int64?,
        routineRepository: any RoutineRepository,
        exerciseRepository: any ExerciseRepository,
        locale: Locale = .current
    ) {
        self.routineId = routineId
        self.routineRepository = routineRepository
        self.exerciseRepository = exerciseRepository
        self.locale = locale
        isLoading = routineId != nil
    }

    var uiState: RoutineEditorUiState {
        RoutineEditorUiState(
            isNew: routineId == nil,
            isLoading: isLoading,
            isMissing: isMissing,
            loadFailed: loadFailed,
            isAddingExercises: pendingAdds > 0,
            rows: rows.map { $0.ui(locale: locale) },
            nameError: nameError,
            showsNoExercisesError: showsNoExercisesError,
            isDiscardDialogPresented: isDiscardDialogPresented,
            isPickerPresented: isPickerPresented,
            isSaving: isSaving,
            isClosed: isClosed,
            errorMessageId: errorMessageId
        )
    }

    /// Kaydedilmemiş değişiklik var mı (ad veya satırlar son yüklenenden farklı).
    var hasUnsavedChanges: Bool {
        !isLoading && !isMissing && !loadFailed && (name != savedName || rows != savedRows)
    }

    func onEvent(_ event: RoutineEditorUiEvent) {
        switch event {
        case .rowsMoved, .moveUpTapped, .moveDownTapped, .rowRemoved, .targetSetsChanged, .repsChanged, .restChanged:
            onRowEvent(event)
        case .addExercisesTapped: isPickerPresented = true
        case .pickerDismissed: isPickerPresented = false
        case .exercisesPicked(let exerciseIds): addExercises(exerciseIds)
        case .saveTapped: save()
        case .backTapped: back()
        case .discardConfirmed:
            isDiscardDialogPresented = false
            isClosed = true
        case .discardCancelled: isDiscardDialogPresented = false
        case .messageShown(let id): if errorMessageId == id { errorMessageId = nil }
        }
    }

    private func onRowEvent(_ event: RoutineEditorUiEvent) {
        switch event {
        case .rowsMoved(let source, let destination): move(from: source, to: destination)
        case .moveUpTapped(let rowId): moveRow(rowId, by: -1)
        case .moveDownTapped(let rowId): moveRow(rowId, by: 1)
        case .rowRemoved(let rowId): rows.removeAll { $0.id == rowId }
        // Aralık Stepper'da; kaydederken domain de sıkıştırır (`RoutineLimits.coerced`).
        case .targetSetsChanged(let rowId, let targetSets): updateRow(rowId) { $0.targetSets = targetSets }
        case .repsChanged(let rowId, let text): updateRow(rowId) { $0.reps = text }
        case .restChanged(let rowId, let text): updateRow(rowId) { $0.rest = text }
        default: break
        }
    }

    /// Düzenlenecek rutini bir kez okur (görünümün `.task`'ında çağrılır; yeni rutinde no-op). İptal edilirse
    /// (görünüm kayboldu) yüklenmemiş sayılır ve sonraki çağrı yeniden dener. Okuma hatası genel hata gösterir.
    func load() async {
        guard let routineId, !hasStartedLoading else { return }
        hasStartedLoading = true
        do {
            var routine: Routine?
            for try await value in routineRepository.observeRoutine(id: routineId) {
                routine = value
                break
            }
            // İptalde dizi değer vermeden bitebilir: bu "rutin yok" değildir.
            try Task.checkCancellation()
            if let routine {
                name = routine.name
                rows = routine.exercises.map {
                    newRow(
                        exercise: $0.exercise,
                        targetSets: $0.targetSets,
                        reps: $0.targetReps.map(String.init) ?? "",
                        rest: $0.restSec.map(String.init) ?? ""
                    )
                }
                savedName = name
                savedRows = rows
            } else {
                isMissing = true
            }
        } catch is CancellationError {
            hasStartedLoading = false
            return
        } catch {
            loadFailed = true
        }
        isLoading = false
    }

    private func addExercises(_ exerciseIds: [Int64]) {
        isPickerPresented = false
        guard !exerciseIds.isEmpty else { return }
        pendingAdds += 1
        lastTask = Task { [exerciseRepository] in
            defer { pendingAdds -= 1 }
            var library: [Exercise] = []
            do {
                for try await exercises in exerciseRepository.observeExercises() {
                    library = exercises
                    break
                }
            } catch {
                showError()
                return
            }
            let byId = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            for exercise in exerciseIds.compactMap({ byId[$0] }) {
                rows.append(newRow(exercise: exercise, targetSets: RoutineLimits.defaultTargetSets))
            }
            if !rows.isEmpty { showsNoExercisesError = false }
        }
    }

    private func newRow(exercise: Exercise, targetSets: Int, reps: String = "", rest: String = "") -> Row {
        defer { nextRowId += 1 }
        return Row(id: nextRowId, exercise: exercise, targetSets: targetSets, reps: reps, rest: rest)
    }

    private func updateRow(_ rowId: Int, _ change: (inout Row) -> Void) {
        guard let index = rows.firstIndex(where: { $0.id == rowId }) else { return }
        change(&rows[index])
    }

    /// `List.onMove` anlamı: `source`'taki satırlar `destination` indeksinin (taşımadan önceki) önüne gelir.
    private func move(from source: IndexSet, to destination: Int) {
        let moving = source.map { rows[$0] }
        var remaining = rows.enumerated().filter { !source.contains($0.offset) }.map(\.element)
        let insertionIndex = destination - source.count { $0 < destination }
        remaining.insert(contentsOf: moving, at: insertionIndex)
        rows = remaining
    }

    private func moveRow(_ rowId: Int, by offset: Int) {
        guard let index = rows.firstIndex(where: { $0.id == rowId }), rows.indices.contains(index + offset)
        else { return }
        rows.swapAt(index, index + offset)
    }

    private func save() {
        guard !isLoading, !isMissing, !loadFailed, !isSaving, pendingAdds == 0 else { return }
        let validName: String?
        do {
            validName = try RoutineName.validated(name)
        } catch {
            nameError = error
            validName = nil
        }
        showsNoExercisesError = rows.isEmpty
        // Hatalı tekrar/dinlenme alanları zaten kırmızı; burada yalnızca kaydetmeyi engeller.
        guard let validName, !rows.isEmpty, rows.allSatisfy(\.isValid) else { return }
        let routine = Routine(
            id: routineId ?? 0,
            name: validName,
            exercises: rows.enumerated().map { index, row in
                RoutineExercise(
                    exercise: row.exercise,
                    position: index,
                    targetSets: row.targetSets,
                    targetReps: row.showsReps ? Int(row.reps) : nil,
                    restSec: Int(row.rest)
                )
            }
        )
        isSaving = true
        lastTask = Task { [routineRepository] in
            do {
                _ = try await SaveRoutine(repository: routineRepository)(routine)
                isClosed = true
            } catch {
                showError()
            }
            isSaving = false
        }
    }

    private func back() {
        guard !isSaving, pendingAdds == 0 else { return }
        if hasUnsavedChanges {
            isDiscardDialogPresented = true
        } else {
            isClosed = true
        }
    }

    private func showError() {
        errorMessageId = nextMessageId
        nextMessageId += 1
    }
}

/// Editör satırının kaydedilmemiş hali; alan metinleri yazıldığı gibi.
private struct Row: Equatable {
    let id: Int
    let exercise: Exercise
    var targetSets: Int
    var reps: String
    var rest: String

    var showsReps: Bool { exercise.type != .duration }

    var isRepsValid: Bool {
        !showsReps || reps.isEmpty || Int(reps).map(RoutineLimits.targetReps.contains) == true
    }

    var isRestValid: Bool {
        rest.isEmpty || Int(rest).map(RoutineLimits.restSec.contains) == true
    }

    var isValid: Bool { isRepsValid && isRestValid }

    func ui(locale: Locale) -> RoutineEditorRowUi {
        RoutineEditorRowUi(
            id: id,
            name: exercise.displayName(for: locale),
            targetSets: targetSets,
            showsReps: showsReps,
            reps: reps,
            rest: rest,
            isRepsValid: isRepsValid,
            isRestValid: isRestValid
        )
    }
}
