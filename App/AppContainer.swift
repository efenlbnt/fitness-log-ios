import DataLayer
import Domain
import Foundation
import UI
import UIKit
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
    let settingsRepository: any SettingsRepository
    let reminderScheduler: any ReminderScheduler
    /// Uygulama ömrü boyunca tek sağlık senkron çalıştırıcısı (spec §9); pencere başına değil, burada bir kez başlar
    /// (iPad'de birden çok pencere açılabilir).
    private let healthSyncTask: Task<Void, Never>
    /// Uygulama ömrü boyunca tek hatırlatıcı çalıştırıcısı (spec §10); sağlık senkronu gibi burada bir kez başlar.
    private let reminderTask: Task<Void, Never>
    /// `UNUserNotificationCenter.delegate` zayıf tutulduğu için burada saklanır.
    private let notificationDelegate: ForegroundNotificationSuppressor?
    #if DEBUG
        /// Ayarlar'daki "Geliştirici" bölümü; release derlemesinde yok.
        private let sampleData: SampleDataAdapter
    #endif

    /// `-uiTesting` başlatma argümanıyla her açılışta hazır egzersizlerle yüklü bellek içi veritabanı kullanılır,
    /// bildirim (dinlenme, hatırlatıcı) planlanmaz ve Apple Sağlık yerine hiçbir şey yazmayan izinli bir gateway ile
    /// her açılışta sıfırlanan ayrı bir `UserDefaults` alanı (ayarlar ve sağlık senkron anahtarı) kullanılır (izin
    /// diyalogları XCUITest'i bloklamasın, gerçek veri değişmesin).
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
        let defaults = isUITesting ? Self.uiTestingDefaults() : .standard
        settingsRepository = UserDefaultsSettingsRepository(defaults: defaults)
        do {
            let database = try isUITesting ? AppDatabase.makeInMemory() : AppDatabase.makeDefault()
            exerciseRepository = GRDBExerciseRepository(writer: database)
            workoutRepository = GRDBWorkoutRepository(writer: database, clock: clock)
            routineRepository = GRDBRoutineRepository(writer: database)
            healthSync = GRDBHealthSyncRepository(
                writer: database,
                defaults: defaults,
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
            reminderScheduler = NoopReminderScheduler()
            notificationDelegate = nil
        } else {
            restNotificationScheduler = UserNotificationRestScheduler(clock: clock)
            reminderScheduler = UserNotificationReminderScheduler(clock: clock)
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
        reminderTask = Self.startReminderRunner(
            settingsRepository: settingsRepository,
            workoutRepository: workoutRepository,
            scheduler: reminderScheduler,
            clock: clock
        )
    }

    private static func startReminderRunner(
        settingsRepository: any SettingsRepository,
        workoutRepository: any WorkoutRepository,
        scheduler: any ReminderScheduler,
        clock: AppClock
    ) -> Task<Void, Never> {
        let runner = ReminderRunner(
            settingsRepository: settingsRepository,
            workoutRepository: workoutRepository,
            rescheduleReminders: RescheduleReminders(
                settingsRepository: settingsRepository,
                workoutRepository: workoutRepository,
                scheduler: scheduler,
                clock: clock
            ),
            // Gün dönümü, saat ve yaz saati değişimi; uygulama askıdayken olduysa ön plana dönünce gelir.
            timeChangeNotifications: [.NSSystemTimeZoneDidChange, UIApplication.significantTimeChangeNotification]
        )
        // `run()` ana aktörde çalışmaz (`@concurrent`) ve iptal edilene kadar sürer.
        return Task { await runner.run() }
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
            healthSync: healthSync,
            settingsRepository: settingsRepository,
            reminderScheduler: reminderScheduler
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

/// UI testlerinde kullanılan, izin vermiş görünen ama hatırlatıcı planlamayan planlayıcı (izin diyaloğu yok).
private struct NoopReminderScheduler: ReminderScheduler {
    func authorizationStatus() async -> NotificationAuthorizationStatus { .authorized }
    func requestAuthorization() async -> Bool { true }
    func replaceReminders(at dates: [Date]) async {}
}
