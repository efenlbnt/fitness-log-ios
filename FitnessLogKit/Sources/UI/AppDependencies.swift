import Domain
import Foundation

/// Kompozisyon kökünün (`AppContainer`) ekranlara verdiği bağımlılıklar.
@MainActor
public struct AppDependencies {
    public let clock: AppClock
    public let exerciseRepository: any ExerciseRepository
    public let workoutRepository: any WorkoutRepository
    public let routineRepository: any RoutineRepository
    /// Uygulama ömrü boyunca tek örnek.
    public let restTimer: RestTimer
    /// Bildirim izni ilk "Antrenman başlat"ta bunun üzerinden istenir.
    public let restNotificationScheduler: any RestNotificationScheduler
    /// Ayarlar'daki sağlık bölümü bu ikisiyle çalışır; biri `nil` ise bölüm gösterilmez (preview, testler).
    public let healthGateway: (any HealthGateway)?
    public let healthSync: (any HealthSyncRepository)?
    /// Ayarlar ekranı bunlarla çalışır; hatırlatıcı açılırken bildirim izni `reminderScheduler` üzerinden istenir.
    /// `nil` = preview, testler.
    public let settingsRepository: (any SettingsRepository)?
    public let reminderScheduler: (any ReminderScheduler)?
    #if DEBUG
        /// Yalnızca debug: Ayarlar'daki "Geliştirici" bölümünün örnek veri işlemleri; `nil` = bölüm gösterilmez.
        /// Init dışında atanır ki mevcut kurulumlar (preview, testler) değişmesin.
        public var sampleData: (any SampleDataControlling)?
    #endif

    public init(
        clock: AppClock,
        exerciseRepository: any ExerciseRepository,
        workoutRepository: any WorkoutRepository,
        routineRepository: any RoutineRepository,
        restTimer: RestTimer,
        restNotificationScheduler: any RestNotificationScheduler,
        healthGateway: (any HealthGateway)? = nil,
        healthSync: (any HealthSyncRepository)? = nil,
        settingsRepository: (any SettingsRepository)? = nil,
        reminderScheduler: (any ReminderScheduler)? = nil
    ) {
        self.clock = clock
        self.exerciseRepository = exerciseRepository
        self.workoutRepository = workoutRepository
        self.routineRepository = routineRepository
        self.restTimer = restTimer
        self.restNotificationScheduler = restNotificationScheduler
        self.healthGateway = healthGateway
        self.healthSync = healthSync
        self.settingsRepository = settingsRepository
        self.reminderScheduler = reminderScheduler
    }
}

#if DEBUG
    /// Yalnızca debug: örnek veri üretimi ve tüm verilerin silinmesi (spec §8). UI, DataLayer'ı görmediği için protokol
    /// burada; uygulamaya özgü (debug) olduğundan Domain'e konmaz. DataLayer'daki `SampleDataGenerator`'a kompozisyon
    /// kökündeki bir adaptörle bağlanır.
    public protocol SampleDataControlling: Sendable {
        /// Tüm antrenman ve rutinleri silip örnek veriyi yazar; yazılan sayıları döndürür.
        func generate(calendar: Calendar) async throws -> (workouts: Int, routines: Int)
        /// Tüm antrenman ve rutinleri siler; egzersiz kütüphanesi değişmez.
        func deleteAll() async throws
    }
#endif
