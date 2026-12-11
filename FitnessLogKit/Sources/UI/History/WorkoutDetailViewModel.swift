import Domain
import Foundation
import Observation

/// Bitmiş bir antrenmanı gösterir, düzenler ve rutin olarak kaydeder (spec §7). Silmez: silme onaylanınca
/// `isDeletionRequested` olur, silmeyi ve "Geri al"ı Geçmiş yapar.
///
/// Düzenlemeler `SaveEditedWorkout` ile kaydedilene kadar yalnızca bu ViewModel'dedir (aktif antrenmandan farklı
/// olarak yazarken hiçbir şey yazılmaz). Alan metinleri (`name`, `note`, `inputs`, `routineName`) `onEvent` içinde
/// senkron güncellenir ve `uiState`'in parçası değildir. Ağırlık seçili birimde (`weightUnitChanged`) yazılır, kg
/// saklanır. Saklanan ağırlığı gösteren metin o değer olarak kaydedilir (açıp kaydetmek 2 ondalığa yuvarlayarak veya
/// birim dönüşümüyle kaydırmaz; spec §10); birim değişince ağırlık metinleri düzenlemedeki kg'dan yeniden yazılır.
@MainActor
@Observable
final class WorkoutDetailViewModel {
    /// Düzenlemedeki ad alanı, yazıldığı gibi.
    private(set) var name = ""
    /// Düzenlemedeki not alanı, yazıldığı gibi.
    private(set) var note = ""
    /// Düzenlemedeki set alanları, `EditSetUi.id`'ye göre.
    private(set) var inputs: [Int64: SetInputText] = [:]
    /// "Rutin olarak kaydet" sheet'indeki ad; doğrudan `TextField`'a bağlanır. Değişince ad hatası temizlenir.
    var routineName = "" {
        didSet {
            if routineName != oldValue { saveAsRoutine?.nameError = nil }
        }
    }

    /// `nil`: ilk değer henüz gelmedi; `.some(nil)`: antrenman yok.
    private var stored: Workout??
    private var loadFailed = false
    private var edit: WorkoutEditUi?
    private var dialog: WorkoutDetailDialog?
    private var saveAsRoutine: SaveAsRoutineDialog?
    private var message: WorkoutDetailMessage?
    private var isDeletionRequested = false

    /// Düzenlemenin başladığı kayıtlı antrenman; kaydederken düzenlemeler buna uygulanır.
    @ObservationIgnored private var editBase: Workout?
    /// Düzenleme başlarken alanlar; kaydedilmemiş değişikliği bulmak için.
    @ObservationIgnored private var initialSnapshot: EditSnapshot?
    /// Düzenlemedeki ağırlıklar kg, `EditSetUi.id`'ye göre; boş alanın kaydı yok. Metin değişince güncellenir;
    /// kaydedilen ve birim değişince metne yazılan değer budur.
    @ObservationIgnored private var editedWeightsKg: [Int64: Double] = [:]
    @ObservationIgnored private var weightUnit: WeightUnit = .kg
    @ObservationIgnored private var nextAddedSetId: Int64 = -1
    @ObservationIgnored private var nextMessageId = 0

    /// Son başlatılan yazma (düzenleme kaydı, rutin olarak kaydetme); testler bekleyebilsin diye okunabilir.
    @ObservationIgnored private(set) var lastTask: Task<Void, Never>?

    private let workoutId: Int64
    private let repository: any WorkoutRepository
    private let saveEditedWorkout: SaveEditedWorkout
    private let saveWorkoutAsRoutine: SaveWorkoutAsRoutine
    private let locale: Locale

    init(
        workoutId: Int64,
        workoutRepository: any WorkoutRepository,
        routineRepository: any RoutineRepository,
        locale: Locale = .current
    ) {
        self.workoutId = workoutId
        repository = workoutRepository
        saveEditedWorkout = SaveEditedWorkout(repository: workoutRepository)
        saveWorkoutAsRoutine = SaveWorkoutAsRoutine(
            workoutRepository: workoutRepository, routineRepository: routineRepository)
        self.locale = locale
    }

    var uiState: WorkoutDetailUiState {
        let content: WorkoutDetailUiState.Content
        switch stored {
        case .none: content = loadFailed ? .loadFailed : .loading
        case .some(.none): content = .notFound
        case .some(.some(let workout)): content = .loaded(detail(workout))
        }
        return WorkoutDetailUiState(
            content: content, edit: edit, dialog: dialog, saveAsRoutine: saveAsRoutine, message: message,
            isDeletionRequested: isDeletionRequested)
    }

    /// Antrenmanı izler; çağıran görev iptal edilince döner (görünümün `.task`'ında çağrılır).
    func observeWorkout() async {
        do {
            for try await workout in repository.observeWorkout(id: workoutId) {
                // Silme istendikten sonra (geri animasyonunda) "bulunamadı" yerine son içerik kalır.
                if workout == nil && isDeletionRequested { continue }
                stored = .some(workout)
            }
        } catch {
            // Okuma hatası: ekran son değerde kalır; hiç gelmediyse hata gösterilir.
            loadFailed = true
        }
    }

    func onEvent(_ event: WorkoutDetailUiEvent) {
        switch event {
        case .editTapped, .nameChanged, .noteChanged, .saveTapped, .cancelTapped, .discardConfirmed:
            onEditEvent(event)
        case .setTextChanged, .addSetTapped, .deleteSetTapped, .removeExerciseTapped:
            onEditRowEvent(event)
        case .saveAsRoutineTapped: openSaveAsRoutine()
        case .saveAsRoutineConfirmed: saveRoutine()
        case .saveAsRoutineDismissed: saveAsRoutine = nil
        case .deleteTapped, .deleteConfirmed:
            dialog = nil
            stopEditing()
            isDeletionRequested = true
        case .dialogDismissed: dialog = nil
        case .messageDismissed(let id): if message?.id == id { message = nil }
        case .weightUnitChanged(let unit): changeWeightUnit(unit)
        }
    }

    private func onEditEvent(_ event: WorkoutDetailUiEvent) {
        switch event {
        case .editTapped: startEditing()
        case .nameChanged(let text): name = String(text.prefix(WorkoutTextLimits.nameMaxLength))
        case .noteChanged(let text): note = String(text.prefix(WorkoutTextLimits.noteMaxLength))
        case .saveTapped: save()
        case .cancelTapped: cancelEditing()
        case .discardConfirmed: stopEditing()
        default: break
        }
    }

    private func onEditRowEvent(_ event: WorkoutDetailUiEvent) {
        guard edit != nil else { return }
        switch event {
        case .setTextChanged(let setId, let field, let text):
            inputs[setId, default: SetInputText()][field] = text
            if field == .weight { editedWeightsKg[setId] = weightKg(text, stored: storedWeightKg(setId: setId)) }
            updateSet(setId) { $0.missingFields.remove(field) }
        case .addSetTapped(let workoutExerciseId):
            guard let index = edit?.exercises.firstIndex(where: { $0.id == workoutExerciseId }) else { return }
            edit?.exercises[index].sets.append(EditSetUi(id: nextAddedSetId))
            nextAddedSetId -= 1
        case .deleteSetTapped(let setId):
            for index in edit?.exercises.indices ?? 0..<0 {
                edit?.exercises[index].sets.removeAll { $0.id == setId }
            }
            inputs[setId] = nil
            editedWeightsKg[setId] = nil
        case .removeExerciseTapped(let workoutExerciseId):
            edit?.exercises.removeAll { $0.id == workoutExerciseId }
        default: break
        }
    }

    private func updateSet(_ setId: Int64, _ change: (inout EditSetUi) -> Void) {
        guard var current = edit else { return }
        for exerciseIndex in current.exercises.indices {
            if let setIndex = current.exercises[exerciseIndex].sets.firstIndex(where: { $0.id == setId }) {
                change(&current.exercises[exerciseIndex].sets[setIndex])
            }
        }
        edit = current
    }

    private func startEditing() {
        guard edit == nil, case .some(.some(let workout)) = stored else { return }
        editBase = workout
        name = workout.name ?? ""
        note = workout.note ?? ""
        inputs = [:]
        editedWeightsKg = [:]
        for set in workout.exercises.flatMap(\.sets) {
            inputs[set.id] = SetInputText(set, unit: weightUnit, locale: locale)
            editedWeightsKg[set.id] = set.weightKg
        }
        edit = WorkoutEditUi(
            exercises: workout.exercises.map { exercise in
                EditExerciseUi(
                    id: exercise.id,
                    name: exercise.exercise.displayName(for: locale),
                    type: exercise.exercise.type,
                    sets: exercise.sets.map { EditSetUi(id: $0.id) }
                )
            })
        initialSnapshot = snapshot()
    }

    private func stopEditing() {
        edit = nil
        editBase = nil
        initialSnapshot = nil
        inputs = [:]
        editedWeightsKg = [:]
        dialog = nil
    }

    private func cancelEditing() {
        guard let edit, !edit.isSaving else { return }
        if snapshot() == initialSnapshot {
            stopEditing()
        } else {
            dialog = .discardChanges
        }
    }

    /// Boş zorunlu alanları işaretler ve `SaveEditedWorkout` ile kaydeder; kaydedilip kaydedilemeyeceğine use case
    /// karar verir. Değişiklik yoksa yalnız düzenlemeden çıkar. Başarısız yazmada düzenleme ve değerleri kalır.
    private func save() {
        guard var edit, !edit.isSaving, let base = editBase else { return }
        guard snapshot() != initialSnapshot else {
            stopEditing()
            return
        }
        let edited = applyEdits(to: base)
        for exerciseIndex in edit.exercises.indices {
            let row = edit.exercises[exerciseIndex]
            let sets = edited.exercises.first { $0.id == row.id }?.sets ?? []
            for (setIndex, set) in zip(row.sets.indices, sets) {
                edit.exercises[exerciseIndex].sets[setIndex].missingFields = set.missingFields(for: row.type)
            }
        }
        edit.isSaving = true
        self.edit = edit
        lastTask = Task { [saveEditedWorkout] in
            let result: SaveEditedWorkoutResult?
            do {
                result = try await saveEditedWorkout(edited)
            } catch {
                result = nil
            }
            self.edit?.isSaving = false
            switch result {
            case .saved: stopEditing()
            case .noSets: dialog = .noSets
            case .missingValues: showMessage(.missingValues)
            case nil: showMessage(.genericError)
            }
        }
    }

    private func openSaveAsRoutine() {
        guard case .some(.some(let workout)) = stored else { return }
        routineName = workout.name ?? ""
        saveAsRoutine = SaveAsRoutineDialog(workoutId: workout.id)
    }

    /// Rutin editörüyle aynı ad kuralı; geçerliyse sheet hemen kapanır (iki kez kaydedilemez).
    private func saveRoutine() {
        guard saveAsRoutine != nil else { return }
        let routine: String
        do {
            routine = try RoutineName.validated(routineName)
        } catch {
            saveAsRoutine?.nameError = error
            return
        }
        saveAsRoutine = nil
        lastTask = Task { [saveWorkoutAsRoutine, workoutId] in
            do {
                // `nil`: antrenman bu arada silindi; bildirilecek bir şey yok.
                if try await saveWorkoutAsRoutine(workoutId: workoutId, name: routine) != nil {
                    showMessage(.routineSaved)
                }
            } catch {
                showMessage(.genericError)
            }
        }
    }

    private func showMessage(_ kind: WorkoutDetailMessage.Kind) {
        message = WorkoutDetailMessage(kind: kind, id: nextMessageId)
        nextMessageId += 1
    }

}

extension WorkoutDetailViewModel {
    /// `base`'e düzenleyicinin adı, notu, egzersizleri ve setleri (düzenleyicideki sırayla). Ayrıştırılamayan metin
    /// boş değer olur; eklenen setler `id = 0` ile yeni set olarak yazılır.
    private func applyEdits(to base: Workout) -> Workout {
        let storedExercises = Dictionary(uniqueKeysWithValues: base.exercises.map { ($0.id, $0) })
        let storedSets = Dictionary(uniqueKeysWithValues: base.exercises.flatMap(\.sets).map { ($0.id, $0) })
        var workout = base
        workout.name = name
        workout.note = note
        workout.exercises = (edit?.exercises ?? []).enumerated().compactMap { index, row in
            guard var exercise = storedExercises[row.id] else { return nil }
            exercise.position = index
            exercise.sets = row.sets.enumerated().map { setIndex, setRow in
                let stored = storedSets[setRow.id]
                var set = stored ?? WorkoutSet(position: setIndex)
                set.position = setIndex
                let text = inputs[setRow.id] ?? SetInputText()
                switch row.type {
                case .weightReps, .bodyweightReps:
                    set.weightKg = editedWeightsKg[setRow.id]
                    set.reps = SetInputFormat.parseReps(text.reps)
                case .duration:
                    set.durationSec = SetInputFormat.parseDurationSec(text.duration)
                }
                return set
            }
            return exercise
        }
        return workout
    }

    /// Seçili birimde yazılmış metnin kg değeri: metin saklanan değeri gösteriyorsa o değer (yuvarlanarak veya birim
    /// dönüşümüyle kaymaz), değilse ayrıştırılmış metin.
    private func weightKg(_ text: String, stored: Double?) -> Double? {
        if let stored, text == SetInputFormat.formatWeight(stored, unit: weightUnit, locale: locale) { return stored }
        return SetInputFormat.parseWeightKg(text, unit: weightUnit)
    }

    private func storedWeightKg(setId: Int64) -> Double? {
        editBase?.exercises.lazy.flatMap(\.sets).first { $0.id == setId }?.weightKg
    }

    /// Açık düzenleyicinin ağırlık metinlerini `unit` biriminde yeniden yazar; başlangıç durumu da aynı şekilde
    /// yazılır ki birim değişimi tek başına kaydedilmemiş değişiklik sayılmasın. Hiçbir şey kaydedilmez.
    private func changeWeightUnit(_ unit: WeightUnit) {
        guard unit != weightUnit else { return }
        weightUnit = unit
        guard edit != nil else { return }
        for (id, kg) in editedWeightsKg {
            inputs[id]?.weight = SetInputFormat.formatWeight(kg, unit: unit, locale: locale)
        }
        for set in editBase?.exercises.flatMap(\.sets) ?? [] {
            guard let kg = set.weightKg else { continue }
            initialSnapshot?.inputs[set.id]?.weight = SetInputFormat.formatWeight(kg, unit: unit, locale: locale)
        }
    }

    private func snapshot() -> EditSnapshot {
        EditSnapshot(
            name: name,
            note: note,
            rows: (edit?.exercises ?? []).map { [$0.id] + $0.sets.map(\.id) },
            inputs: inputs
        )
    }

    private func detail(_ workout: Workout) -> WorkoutDetailUi {
        WorkoutDetailUi(
            id: workout.id,
            name: workout.name,
            note: workout.note,
            startedAt: workout.startedAt,
            finishedAt: workout.finishedAt,
            duration: workout.duration,
            volumeKg: workout.totalVolumeKg,
            exercises: workout.exercises.map { exercise in
                DetailExerciseUi(
                    id: exercise.id,
                    name: exercise.exercise.displayName(for: locale),
                    type: exercise.exercise.type,
                    sets: exercise.sets
                )
            }
        )
    }
}

/// Düzenleyicinin karşılaştırılabilir hali: her satır `[egzersiz id, set id'leri…]`.
private struct EditSnapshot: Equatable {
    let name: String
    let note: String
    let rows: [[Int64]]
    var inputs: [Int64: SetInputText]
}
