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
    let healthGateway: any HealthGateway
    let healthSync: any HealthSyncRepository
    /// Uygulama ömrü boyunca tek sağlık senkron çalıştırıcısı (spec §9); pencere başına değil, burada bir kez başlar
    /// (iPad'de birden çok pencere açılabilir).
    private let healthSyncTask: Task<Void, Never>
    /// `UNUserNotificationCenter.delegate` zayıf tutulduğu için burada saklanır.
    private let notificationDelegate: ForegroundNotificationSuppressor?
    #if DEBUG
        /// Ayarlar'daki "Geliştirici" bölümü; release derlemesinde yok.
        private let sampleData: SampleDataAdapter
    #endif

    /// `-uiTesting` başlatma argümanıyla her açılışta hazır egzersizlerle yüklü bellek içi veritabanı kullanılır,
    /// bildirim planlanmaz ve Apple Sağlık yerine hiçbir şey yazmayan izinli bir gateway ile her açılışta sıfırlanan
    /// ayrı bir `UserDefaults` alanı kullanılır (izin diyalogları XCUITest'i bloklamasın, gerçek veri değişmesin).
    /// Debug'da `-uiTesting -healthKitDemo` aynı kurulumu gerçek HealthKit gateway'iyle açar (elle Sağlık denemesi).
    init(clock: AppClock = .system) {
        self.clock = clock
        let arguments = ProcessInfo.processInfo.arguments
        let isUITesting = arguments.contains("-uiTesting")
        #if DEBUG
            // Elle uçtan uca Sağlık denemesi: `-uiTesting` gibi bellek içi veritabanı, ama yazma gerçek HealthKit'e.
            let writesToRealHealth = !isUITesting || arguments.contains("-healthKitDemo")
        #else
            let writesToRealHealth = !isUITesting
        #endif
        do {
            let database = try isUITesting ? AppDatabase.makeInMemory() : AppDatabase.makeDefault()
            exerciseRepository = GRDBExerciseRepository(writer: database)
            workoutRepository = GRDBWorkoutRepository(writer: database, clock: clock)
            routineRepository = GRDBRoutineRepository(writer: database)
            healthSync = GRDBHealthSyncRepository(
                writer: database,
                defaults: isUITesting ? Self.uiTestingDefaults() : .standard,
                clock: clock
            )
            #if DEBUG
                sampleData = SampleDataAdapter(generator: SampleDataGenerator(writer: database, clock: clock))
            #endif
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
        healthGateway = writesToRealHealth ? HealthKitGateway() : UITestingHealthGateway()
        let healthSyncRunner = HealthSyncRunner(
            healthSync: healthSync,
            syncHealth: SyncHealth(healthSync: healthSync, gateway: healthGateway, workoutRepository: workoutRepository)
        )
        // `run()` ana aktörde çalışmaz (`@concurrent`) ve iptal edilene kadar sürer.
        healthSyncTask = Task { await healthSyncRunner.run() }
    }

    private static func uiTestingDefaults() -> UserDefaults {
        let suiteName = "com.efenlbnt.fitnesslog.uitesting"
        UserDefaults().removePersistentDomain(forName: suiteName)
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            fatalError("UI test UserDefaults alanı açılamadı")
        }
        return defaults
    }

    var dependencies: AppDependencies {
        var dependencies = AppDependencies(
            clock: clock,
            exerciseRepository: exerciseRepository,
            workoutRepository: workoutRepository,
            routineRepository: routineRepository,
            restTimer: restTimer,
            restNotificationScheduler: restNotificationScheduler,
            healthGateway: healthGateway,
            healthSync: healthSync
        )
        #if DEBUG
            dependencies.sampleData = sampleData
        #endif
        return dependencies
    }
}

#if DEBUG
    /// UI, DataLayer'ı görmez: DataLayer'daki üreticiyi UI'nin protokolüne kompozisyon kökü bağlar.
    private struct SampleDataAdapter: SampleDataControlling {
        let generator: SampleDataGenerator

        func generate(calendar: Calendar) async throws -> (workouts: Int, routines: Int) {
            try await generator.generate(calendar: calendar)
        }

        func deleteAll() async throws {
            try await generator.deleteAll()
        }
    }
#endif

/// UI testlerinde kullanılan, izin vermiş görünen ama Apple Sağlık'a hiçbir şey yazmayan gateway.
private struct UITestingHealthGateway: HealthGateway {
    var isAvailable: Bool { true }
    func authorizationStatus() -> HealthAuthorizationStatus { .authorized }
    func requestAuthorization() async {}
    func upsert(_ workout: Workout, version: Int64) async throws {}
    func delete(workoutId: Int64) async throws {}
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
