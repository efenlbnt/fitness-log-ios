import Domain
import Foundation
import Observation

/// Devam eden antrenmanın ViewModel'i: set kaydı, egzersiz ekleme/çıkarma, bitirme ve iptal. Başlatma
/// `WorkoutStartViewModel`'dedir.
///
/// Her düzenleme hemen ayrıştırılıp kaydedilir (spec §5); bitirme kayıtlı durumu okur. Yazmalar yapıldıkları sırayla
/// tek tek çalışır; başarısız yazma genel hata mesajı gösterir.
///
/// Alan metinleri (`inputs`) `onEvent` içinde senkron güncellenir ve `uiState`'in parçası değildir. Bir setin metni
/// set ilk görüldüğünde kayıtlı değerden kurulur; sonra yazılan metin geçerlidir (tamamlamada ipucuyla dolan
/// değerler hariç). Setlerin en son değerleri (`sets`) burada tutulur — setlerin tek yazarı bu ViewModel'dir — ve
/// yazmalar ile ipuçları bunlardan kurulur; böylece tike basınca son yazılan değer kaybolmaz.
///
/// Ağırlık alanları seçili birimde (`weightUnitChanged`) yazılır ve ayrıştırılır, kg saklanır. Birim değişince
/// ağırlık metinleri en son değerlerden yeniden yazılır; hiçbir şey kaydedilmez (kayma yok, spec §10).
@MainActor
@Observable
final class ActiveWorkoutViewModel {
    /// Set id'sine göre alan metinleri; kaydı olmayan setin alanları boştur.
    private(set) var inputs: [Int64: SetInputText] = [:]

    /// `nil`: ilk değer henüz gelmedi; `.some(nil)`: devam eden antrenman yok.
    private var active: ActiveWorkout??
    private var sets: [Int64: WorkoutSet] = [:]
    private var missingFields: [Int64: Set<SetField>] = [:]
    private var dialog: WorkoutDialog?
    private var isPickerPresented = false
    private var message: WorkoutMessage?
    private var celebration: RecordCelebration?
    /// Kutlama kapatılınca gösterilecek "Antrenman kaydedildi" mesajı.
    private var messageAfterCelebration: WorkoutMessage.Kind?
    private var nextMessageId = 0
    private var weightUnit: WeightUnit = .kg

    /// Sıradaki son yazma; testler bekleyebilsin diye okunabilir.
    @ObservationIgnored private(set) var lastWrite: Task<Void, Never>?

    private let repository: any WorkoutRepository
    private let clock: AppClock
    private let restTimer: RestTimer
    private let locale: Locale
    /// Varsayılan dinlenme ayarı buradan, set tamamlanınca okunur; `nil` = `RestTimerState.defaultRestSec`.
    private let settingsRepository: (any SettingsRepository)?

    init(
        repository: any WorkoutRepository,
        clock: AppClock,
        restTimer: RestTimer,
        settingsRepository: (any SettingsRepository)? = nil,
        locale: Locale = .current
    ) {
        self.repository = repository
        self.clock = clock
        self.restTimer = restTimer
        self.settingsRepository = settingsRepository
        self.locale = locale
    }

    var uiState: ActiveWorkoutUiState {
        ActiveWorkoutUiState(
            content: content, dialog: dialog, isPickerPresented: isPickerPresented, message: message,
            celebration: celebration)
    }

    // Düz olay dağıtımı: karmaşıklık yalnızca case sayısından gelir; yardımcıya bölmek erişilemez `default` gerektirir.
    // swiftlint:disable:next cyclomatic_complexity
    func onEvent(_ event: ActiveWorkoutUiEvent) {
        switch event {
        case .setTextChanged, .completeTapped, .addSetTapped, .deleteSetTapped, .removeExerciseTapped:
            onSetTableEvent(event)
        case .addExercisesTapped: isPickerPresented = true
        case .pickerDismissed: isPickerPresented = false
        case .exercisesPicked(let exerciseIds): addExercises(exerciseIds)
        case .finishTapped: askToFinish()
        case .finishConfirmed: finish()
        case .discardTapped: dialog = .confirmDiscard
        case .discardConfirmed: discard()
        case .dialogDismissed: dialog = nil
        case .messageShown(let id): message = message?.id == id ? nil : message
        case .celebrationDismissed: dismissCelebration()
        case .weightUnitChanged(let unit): changeWeightUnit(unit)
        }
    }

    private func onSetTableEvent(_ event: ActiveWorkoutUiEvent) {
        switch event {
        case .setTextChanged(let setId, let field, let text): changeText(setId: setId, field: field, text: text)
        case .completeTapped(let setId): toggleCompleted(setId: setId)
        case .addSetTapped(let workoutExerciseId):
            write { [repository] in _ = try await repository.addSet(workoutExerciseId: workoutExerciseId, set: .empty) }
        case .deleteSetTapped(let setId):
            write { [repository] in try await repository.deleteSet(id: setId) }
        case .removeExerciseTapped(let workoutExerciseId):
            write { [repository] in try await repository.removeExercise(workoutExerciseId: workoutExerciseId) }
        default: break
        }
    }

    /// Devam eden antrenmanı izler; çağıran görev iptal edilince döner (görünümün `.task`'ında çağrılır).
    func observeActiveWorkout() async {
        do {
            for try await active in ObserveActiveWorkout(repository: repository)() {
                sync(active)
            }
        } catch {
            // Okuma hatası: ekran son gelen değerde kalır. İlk değer hiç gelmediyse yükleniyor'da takılmamak için
            // başlat ekranına düşülür; `StartWorkout` devam eden antrenmanı yeniden kullanır, ikincisini açmaz.
            if active == nil { active = .some(nil) }
            showMessage(.genericError)
        }
    }

    /// İlk kez görülen setleri devralır, silinenleri unutur.
    private func sync(_ active: ActiveWorkout?) {
        // Yeni antrenman başladı: önceki antrenmanın "Antrenman kaydedildi" mesajı (ve eylemi) ile bekleyen
        // kutlaması artık geçersiz.
        if case .some(nil) = self.active, active != nil {
            if case .workoutSaved? = message?.kind { message = nil }
            clearCelebration()
        }
        self.active = .some(active)
        let stored = active?.workout.exercises.flatMap(\.sets) ?? []
        for set in stored where sets[set.id] == nil {
            sets[set.id] = set
            inputs[set.id] = SetInputText(set, unit: weightUnit, locale: locale)
        }
        let storedIds = Set(stored.map(\.id))
        for id in sets.keys where !storedIds.contains(id) {
            sets[id] = nil
            inputs[id] = nil
            missingFields[id] = nil
        }
    }

    /// Kayıtlı antrenman, setleri buradaki en son değerlerle.
    private var current: ActiveWorkout? {
        guard case .some(.some(var active)) = active else { return nil }
        for exerciseIndex in active.workout.exercises.indices {
            for setIndex in active.workout.exercises[exerciseIndex].sets.indices {
                let set = active.workout.exercises[exerciseIndex].sets[setIndex]
                active.workout.exercises[exerciseIndex].sets[setIndex] = sets[set.id] ?? set
            }
        }
        return active
    }

    private func changeText(setId: Int64, field: SetField, text: String) {
        guard let stored = sets[setId], let (workoutExercise, _) = current?.locate(setId: setId) else { return }
        inputs[setId, default: SetInputText()][field] = text
        missingFields[setId]?.remove(field)
        var updated = stored.with(field, parsedFrom: text, unit: weightUnit)
        // Zorunlu bir alan boşaltılınca set artık tamamlanmış sayılamaz.
        if updated.missingFields(for: workoutExercise.exercise.type).contains(field) { updated.completed = false }
        save(updated)
    }

    /// Seti tamamlar ya da tamamlanmasını geri alır. Dinlenme sayacı tamamlama yazmasının sonucunu beklemeden
    /// başlar (iyimser, Android gibi); yazma başarısız olursa genel hata mesajı gösterilir.
    private func toggleCompleted(setId: Int64) {
        guard let set = sets[setId], let active = current, let (workoutExercise, index) = active.locate(setId: setId)
        else { return }
        guard !set.completed else {
            var undone = set
            undone.completed = false
            save(undone)
            return
        }
        let type = workoutExercise.exercise.type
        let hint = active.hint(for: workoutExercise, setIndex: index)
        // Ekranda ne görünüyorsa o kaydedilir: ayrıştırılamayan metin (ör. tekrar "0") ipucuyla doldurulmaz.
        let unparsable = inputs[setId]?.unparsableFields ?? []
        switch CompleteSet.prepare(set, type: type, hint: hint) {
        case .completed(let completed) where unparsable.isEmpty:
            sets[setId] = completed
            inputs[setId] = SetInputText(completed, unit: weightUnit, locale: locale)
            missingFields[setId] = nil
            write { [repository] in _ = try await CompleteSet(repository: repository)(set, type: type, hint: hint) }
            let defaultRestSec = settingsRepository?.current.defaultRestSec ?? RestTimerState.defaultRestSec
            restTimer.start(durationSec: RestTimerState.restSec(for: workoutExercise, defaultRestSec: defaultRestSec))
        case .completed:
            missingFields[setId] = unparsable
        case .missingValues(let fields):
            missingFields[setId] = fields.union(unparsable)
        }
    }

    /// Ağırlık metinlerini en son değerlerden `unit` biriminde yeniden yazar; kaydetmez.
    private func changeWeightUnit(_ unit: WeightUnit) {
        guard unit != weightUnit else { return }
        weightUnit = unit
        for (id, set) in sets {
            inputs[id, default: SetInputText()].weight =
                set.weightKg.map { SetInputFormat.formatWeight($0, unit: unit, locale: locale) } ?? ""
        }
    }

    private func addExercises(_ exerciseIds: [Int64]) {
        isPickerPresented = false
        guard let workoutId = current?.workout.id, !exerciseIds.isEmpty else { return }
        write { [repository] in
            try await AddExercisesToWorkout(repository: repository)(workoutId: workoutId, exerciseIds: exerciseIds)
        }
    }

    private func askToFinish() {
        guard let active = current else { return }
        let all = active.workout.exercises.flatMap(\.sets)
        let incomplete = all.count { !$0.completed }
        dialog = incomplete == all.count ? .noCompletedSets : .confirmFinish(incompleteSetCount: incomplete)
    }

    private func finish() {
        dialog = nil
        guard let workout = current?.workout else { return }
        let workoutId = workout.id
        write { [repository, clock] in
            switch try await FinishWorkout(repository: repository, clock: clock)(workoutId: workoutId) {
            case .finished:
                self.restTimer.skip()
                // Antrenman kaydedildi; rekorlar tespit edilemezse yalnızca kutlama atlanır. Kutlama yalnız 1RM
                // rekorunda (Android ile aynı); yoksa mesaj hemen gelir.
                let records = (try? await DetectNewRecords(repository: repository)(workoutId: workoutId)) ?? []
                let saved = WorkoutMessage.Kind.workoutSaved(workoutId: workoutId, name: workout.name)
                if let celebration = RecordCelebration(workoutId: workoutId, records: records, locale: self.locale) {
                    self.celebration = celebration
                    self.messageAfterCelebration = saved
                } else {
                    self.showMessage(saved)
                }
            case .noCompletedSets:
                self.dialog = .noCompletedSets
            case .notFound:
                break  // Bu arada iptal edildi: bildirilecek bir şey yok.
            }
        }
    }

    /// Önce kutlama, sonra "Antrenman kaydedildi" (spec §8).
    private func dismissCelebration() {
        celebration = nil
        if let kind = messageAfterCelebration {
            messageAfterCelebration = nil
            showMessage(kind)
        }
    }

    /// Bekleyen kutlamayı ve ardından gelecek mesajı, mesajı göstermeden düşürür.
    private func clearCelebration() {
        celebration = nil
        messageAfterCelebration = nil
    }

    private func discard() {
        dialog = nil
        clearCelebration()
        guard let workoutId = current?.workout.id else { return }
        write { [repository] in
            try await DiscardWorkout(repository: repository)(workoutId: workoutId)
            self.restTimer.skip()
        }
    }

    private func save(_ set: WorkoutSet) {
        guard sets[set.id] != set else { return }
        sets[set.id] = set
        write { [repository] in try await repository.updateSet(set) }
    }

    /// `block`'u önceden başlatılmış tüm yazmalardan sonra çalıştırır; hata verirse genel hata mesajı gösterir.
    private func write(_ block: @escaping @MainActor () async throws -> Void) {
        let previous = lastWrite
        lastWrite = Task {
            await previous?.value
            do {
                try await block()
            } catch {
                showMessage(.genericError)
            }
        }
    }

    private func showMessage(_ kind: WorkoutMessage.Kind) {
        message = WorkoutMessage(kind: kind, id: nextMessageId)
        nextMessageId += 1
    }

    private var content: ActiveWorkoutUiState.Content {
        guard let loaded = active else { return .loading }
        guard loaded != nil, let active = current else { return .noActiveWorkout }
        return .active(
            ActiveWorkoutUi(
                workoutId: active.workout.id,
                name: active.workout.name,
                startedAt: active.workout.startedAt,
                exercises: active.workout.exercises.map { workoutExercise in
                    ActiveExerciseUi(
                        id: workoutExercise.id,
                        name: workoutExercise.exercise.displayName(for: locale),
                        type: workoutExercise.exercise.type,
                        sets: workoutExercise.sets.enumerated().map { index, set in
                            SetRowUi(
                                id: set.id,
                                index: index,
                                completed: set.completed,
                                previous: active.previousSet(exerciseId: workoutExercise.exercise.id, setIndex: index),
                                hint: active.hint(for: workoutExercise, setIndex: index),
                                missingFields: missingFields[set.id] ?? []
                            )
                        }
                    )
                }
            )
        )
    }
}

extension ActiveWorkout {
    /// `setId`'li seti içeren antrenman egzersizi ve setin onun içindeki indeksi.
    fileprivate func locate(setId: Int64) -> (WorkoutExercise, Int)? {
        for workoutExercise in workout.exercises {
            if let index = workoutExercise.sets.firstIndex(where: { $0.id == setId }) {
                return (workoutExercise, index)
            }
        }
        return nil
    }
}

extension WorkoutSet {
    /// Yeni açılan boş set (`position` repository'de belirlenir).
    fileprivate static let empty = WorkoutSet(position: 0)
}
