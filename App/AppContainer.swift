import DataLayer
import Domain
import Foundation
import UI
import UserNotifications

/// Kompozisyon kökü: uygulamanın bağımlılıklarını tek yerde kurar.
@MainActor
final class AppContainer {
    let clock: AppClock
    let exerciseRepository: any ExerciseRepository
    let workoutRepository: any WorkoutRepository
    let routineRepository: any RoutineRepository
    /// Uygulama ömrü boyunca tek dinlenme sayacı.
    let restTimer: RestTimer
    let restNotificationScheduler: any RestNotificationScheduler
    /// `UNUserNotificationCenter.delegate` zayıf tutulduğu için burada saklanır.
    private let notificationDelegate: ForegroundNotificationSuppressor?

    /// `-uiTesting` başlatma argümanıyla her açılışta hazır egzersizlerle yüklü bellek içi veritabanı kullanılır ve
    /// bildirim planlanmaz (izin diyaloğu XCUITest'i bloklamasın).
    init(clock: AppClock = .system) {
        self.clock = clock
        let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")
        do {
            let database = try isUITesting ? AppDatabase.makeInMemory() : AppDatabase.makeDefault()
            exerciseRepository = GRDBExerciseRepository(writer: database)
            workoutRepository = GRDBWorkoutRepository(writer: database)
            routineRepository = GRDBRoutineRepository(writer: database)
        } catch {
            // Veritabanı açılamıyor veya migration başarısız: uygulama veri olmadan çalışamaz.
            fatalError("Veritabanı açılamadı: \(error)")
        }
        if isUITesting {
            restNotificationScheduler = NoopRestNotificationScheduler()
            notificationDelegate = nil
        } else {
            restNotificationScheduler = UserNotificationRestScheduler(clock: clock)
            let delegate = ForegroundNotificationSuppressor()
            UNUserNotificationCenter.current().delegate = delegate
            notificationDelegate = delegate
        }
        restTimer = RestTimer(clock: clock, scheduler: restNotificationScheduler)
    }

    var dependencies: AppDependencies {
        AppDependencies(
            clock: clock,
            exerciseRepository: exerciseRepository,
            workoutRepository: workoutRepository,
            routineRepository: routineRepository,
            restTimer: restTimer,
            restNotificationScheduler: restNotificationScheduler
        )
    }
}

/// UI testlerinde kullanılan, bildirim planlamayan planlayıcı.
private struct NoopRestNotificationScheduler: RestNotificationScheduler {
    func requestAuthorizationIfNeeded() async {}
    func schedule(at date: Date) {}
    func cancel() {}
}

/// Uygulama ön plandayken bildirimi göstermez: dinlenme bildirimi (şu an tek bildirim) yalnızca arka planda
/// gelmeli, ön planda sayaç banner'ı zaten görünür (spec §5).
private final class ForegroundNotificationSuppressor: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        []
    }
}
