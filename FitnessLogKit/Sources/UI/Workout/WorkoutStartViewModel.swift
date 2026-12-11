import Domain
import Foundation
import OSLog
import Observation

/// Devam eden antrenman yokken gösterilen başlat ekranının durumu: rutin kartları, başlatma, rutin silme onayı ve
/// "Rutin olarak kaydet" ad sheet'i. Ad metni `WorkoutStartViewModel.routineName`'dedir.
struct WorkoutStartUiState: Equatable {
    /// Ada göre sıralı rutinler; `nil` = henüz yüklenmedi.
    var routines: [RoutineSummaryUi]?
    /// Başlatma sürüyor; başlat düğmeleri ikinci kez basılamaz.
    var isStarting = false
    /// Silinmesi onay bekleyen rutin; `nil` = onay yok.
    var pendingDeletion: RoutineSummaryUi?
    /// "Rutin olarak kaydet" sheet'i; `nil` = kapalı.
    var saveAsRoutine: SaveAsRoutineDialog?
    /// Gösterilecek tek seferlik mesaj; gösterilince `.messageShown(id:)` gönderilir.
    var message: WorkoutStartMessage?
}

/// Başlat ekranındaki rutin kartı.
struct RoutineSummaryUi: Equatable, Identifiable {
    let id: Int64
    let name: String
    /// Rutin sırasıyla, uygulama diline göre çözülmüş egzersiz adları.
    let exerciseNames: [String]
}

/// Bitirilen antrenmanı rutin olarak kaydetme sheet'i.
struct SaveAsRoutineDialog: Equatable {
    let workoutId: Int64
    /// Son kaydetme denemesinin ad hatası; ad değişince temizlenir.
    var nameError: RoutineNameError?
}

/// Başlat ekranının tek seferlik mesajı; her mesaj yeni bir `id` alır.
struct WorkoutStartMessage: Equatable {
    enum Kind: Equatable {
        case routineSaved
        /// Bir yazma başarısız oldu.
        case genericError
    }

    let kind: Kind
    let id: Int
}

enum WorkoutStartUiEvent {
    /// Boş antrenman başlatır.
    case startTapped
    case startRoutineTapped(id: Int64)
    case deleteRoutineTapped(id: Int64)
    case deleteConfirmed
    case deleteCancelled
    /// Bitirme toast'undaki eylem: ad alanı antrenmanın adıyla (`name`) açılır.
    case saveAsRoutineTapped(workoutId: Int64, name: String?)
    case saveAsRoutineConfirmed
    case saveAsRoutineDismissed
    case messageShown(id: Int)
}

/// Başlat ekranının ViewModel'i. Başlayan antrenman veritabanından gelir; ekran geçişini aktif antrenmanı izleyen
/// `ActiveWorkoutViewModel` yapar.
@MainActor
@Observable
final class WorkoutStartViewModel {
    private static let logger = Logger(subsystem: "com.efenlbnt.fitnesslog", category: "WorkoutStart")

    private(set) var uiState = WorkoutStartUiState()

    /// "Rutin olarak kaydet" sheet'indeki ad; doğrudan `TextField`'a bağlanır ve senkron tutulur (spec §11).
    /// Değer değişince yalnızca ad hatası temizlenir.
    var routineName = "" {
        didSet {
            if routineName != oldValue { uiState.saveAsRoutine?.nameError = nil }
        }
    }

    /// Son başlatılan iş (başlatma, silme, rutin olarak kaydetme); testler bekleyebilsin diye okunabilir.
    @ObservationIgnored private(set) var lastTask: Task<Void, Never>?
    /// Son "rutin olarak kaydet" yazması; testler bekleyebilsin diye okunabilir.
    @ObservationIgnored private(set) var saveTask: Task<Void, Never>?
    /// Her başlatmada artar: başlatmadan önce istenip sonra biten kaydetmenin mesajı (başlat ekranı artık
    /// görünmüyor) gösterilmez.
    @ObservationIgnored private var startCount = 0
    private var nextMessageId = 0
    private let startWorkout: StartWorkout
    private let startWorkoutFromRoutine: StartWorkoutFromRoutine
    private let saveWorkoutAsRoutine: SaveWorkoutAsRoutine
    private let routineRepository: any RoutineRepository
    private let notificationScheduler: any RestNotificationScheduler
    private let locale: Locale

    init(
        workoutRepository: any WorkoutRepository,
        routineRepository: any RoutineRepository,
        clock: AppClock,
        notificationScheduler: any RestNotificationScheduler,
        locale: Locale = .current
    ) {
        startWorkout = StartWorkout(repository: workoutRepository, clock: clock)
        startWorkoutFromRoutine = StartWorkoutFromRoutine(repository: workoutRepository, clock: clock)
        saveWorkoutAsRoutine = SaveWorkoutAsRoutine(
            workoutRepository: workoutRepository, routineRepository: routineRepository)
        self.routineRepository = routineRepository
        self.notificationScheduler = notificationScheduler
        self.locale = locale
    }

    func onEvent(_ event: WorkoutStartUiEvent) {
        switch event {
        case .startTapped:
            start { [startWorkout] in _ = try await startWorkout() }
        case .startRoutineTapped(let id):
            // Rutin bu arada silindiyse `nil` döner: sessizce hiçbir şey yapılmaz (spec §6).
            start { [startWorkoutFromRoutine] in _ = try await startWorkoutFromRoutine(routineId: id) }
        case .deleteRoutineTapped(let id):
            uiState.pendingDeletion = uiState.routines?.first { $0.id == id }
        case .deleteConfirmed:
            deleteRoutine()
        case .deleteCancelled:
            uiState.pendingDeletion = nil
        case .saveAsRoutineTapped(let workoutId, let name):
            routineName = name ?? ""
            uiState.saveAsRoutine = SaveAsRoutineDialog(workoutId: workoutId)
        case .saveAsRoutineConfirmed:
            saveAsRoutine()
        case .saveAsRoutineDismissed:
            uiState.saveAsRoutine = nil
        case .messageShown(let id):
            if uiState.message?.id == id { uiState.message = nil }
        }
    }

    /// Rutinleri izler; çağıran görev iptal edilince döner (görünümün `.task`'ında çağrılır).
    func observeRoutines() async {
        do {
            for try await routines in routineRepository.observeRoutines() {
                uiState.routines = summaries(routines)
            }
        } catch is CancellationError {
            // Görünüm kapandı: hata değil.
        } catch {
            // Okuma hatası: liste son gelen değerde kalır; hiç gelmediyse boş gösterilir. Loglanır: sahada
            // görülen "Henüz rutin yok" gözleminin olası nedeni bu dal (BACKLOG).
            Self.logger.error("Routine observation failed: \(String(describing: error), privacy: .public)")
            if uiState.routines == nil { uiState.routines = [] }
        }
    }

    private func start(_ block: @escaping @MainActor () async throws -> Void) {
        guard !uiState.isStarting else { return }
        uiState.isStarting = true
        // Yeni antrenman başlıyor: bekleyen mesaj ("Rutin kaydedildi" vb.) artık ilgisiz.
        uiState.message = nil
        startCount += 1
        lastTask = Task {
            // Bildirim izni ilk başlatta sorulur (sonra no-op); reddedilse de antrenman başlar.
            await notificationScheduler.requestAuthorizationIfNeeded()
            do {
                try await block()
            } catch {
                showMessage(.genericError)
            }
            uiState.isStarting = false
        }
    }

    private func deleteRoutine() {
        guard let routine = uiState.pendingDeletion else { return }
        uiState.pendingDeletion = nil
        lastTask = Task { [routineRepository] in
            do {
                try await routineRepository.deleteRoutine(id: routine.id)
            } catch {
                showMessage(.genericError)
            }
        }
    }

    /// Rutin editörüyle aynı ad kuralı; geçerliyse sheet hemen kapanır (iki kez kaydedilemez).
    private func saveAsRoutine() {
        guard let dialog = uiState.saveAsRoutine else { return }
        let name: String
        do {
            name = try RoutineName.validated(routineName)
        } catch {
            uiState.saveAsRoutine?.nameError = error
            return
        }
        uiState.saveAsRoutine = nil
        let startCountAtSave = startCount
        saveTask = Task { [saveWorkoutAsRoutine] in
            let kind: WorkoutStartMessage.Kind?
            do {
                // `nil`: antrenman bu arada silindi; bildirilecek bir şey yok.
                let routineId = try await saveWorkoutAsRoutine(workoutId: dialog.workoutId, name: name)
                kind = routineId == nil ? nil : .routineSaved
            } catch {
                kind = .genericError
            }
            if let kind, startCount == startCountAtSave { showMessage(kind) }
        }
        lastTask = saveTask
    }

    private func showMessage(_ kind: WorkoutStartMessage.Kind) {
        uiState.message = WorkoutStartMessage(kind: kind, id: nextMessageId)
        nextMessageId += 1
    }

    /// Uygulama dilinde ada göre sıralı (repository'nin NOCASE sırası yalnız ASCII'dir), eşitlikte id'ye göre.
    private func summaries(_ routines: [Routine]) -> [RoutineSummaryUi] {
        routines
            .sorted {
                switch $0.name.compare($1.name, options: .caseInsensitive, locale: locale) {
                case .orderedAscending: true
                case .orderedDescending: false
                case .orderedSame: $0.id < $1.id
                }
            }
            .map { routine in
                RoutineSummaryUi(
                    id: routine.id,
                    name: routine.name,
                    exerciseNames: routine.exercises.map { $0.exercise.displayName(for: locale) }
                )
            }
    }
}
