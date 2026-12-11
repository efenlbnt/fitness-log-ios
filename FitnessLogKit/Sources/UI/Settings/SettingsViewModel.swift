import Domain
import Foundation
import OSLog
import Observation

/// Ayarlar ekranının ViewModel'i: kullanıcı ayarları, hatırlatıcı, CSV dışa aktarma (spec §10) ve sağlık senkronu
/// bölümü (spec §9 "Ayarlar UI").
///
/// Ayarlar depodan izlenir; ilk değer `SettingsRepository.current`'tan senkron okunur. Ayar yazmaları senkron ve
/// hatasızdır; hatırlatıcının bildirimlerini ayar değişince `ReminderRunner` yeniden kurar.
///
/// Hatırlatıcı açılırken önce bildirim izni istenir; izin verilirse hatırlatıcı açık kaydedilir (gün seçili değilse
/// bugün seçilir), verilmezse kapalı kalır ve mesaj sistem Ayarları'na yönlendirir (Android ile aynı).
///
/// CSV önce hazırlanır (arka planda), sonra ekran kaydetme penceresini açar; 0 antrenmanda da yalnızca başlıklı dosya
/// kaydedilir ve mesaj bunu söyler (Android ile aynı).
///
/// Sağlık izni gözlenemez: ekran her göründüğünde ve uygulama her öne geldiğinde (`.screenActive`) yeniden okunur.
/// Senkronu açmak (anahtar veya kartta "İzin ver") her zaman `SetHealthSyncEnabled(true)`'dur: tam ve idempotent
/// yeniden senkron. Sağlık hataları kullanıcıya gösterilmez, loglanır; yalnız anahtar yazılamazsa genel hata mesajı
/// çıkar (spec §11 "Yazma hataları genel hata mesajına döner").
@MainActor
@Observable
final class SettingsViewModel {
    private static let logger = Logger(subsystem: "com.efenlbnt.fitnesslog", category: "Settings")

    /// Depodaki anahtar; `nil` = henüz okunmadı (bölüm gizli).
    private var storedSyncEnabled: Bool?
    private var authorization: HealthAuthorizationStatus
    /// Süren anahtar değişikliğinin hedef değeri: sürerken anahtar bunu gösterir, kart gizlenir ve yeni değişiklik
    /// yok sayılır.
    private var updatingSyncTo: Bool?
    private var message: SettingsMessage?
    @ObservationIgnored private var nextMessageId = 0

    private var settings: UserSettings
    /// Hatırlatıcı açılıyor (izin diyaloğu açık olabilir): anahtar açık görünür, yeni açma yok sayılır.
    private var isEnablingReminder = false
    private var isExporting = false
    private var pendingExport: CsvExportFile?

    /// Son başlatılan anahtar değişikliği; testler bekleyebilsin diye okunabilir.
    @ObservationIgnored private(set) var lastUpdate: Task<Void, Never>?
    /// Son başlatılan hatırlatıcı veya dışa aktarma işi; testler bekleyebilsin diye okunabilir.
    @ObservationIgnored private(set) var lastTask: Task<Void, Never>?

    private let isHealthAvailable: Bool
    private let gateway: any HealthGateway
    private let healthSync: any HealthSyncRepository
    private let setHealthSyncEnabled: SetHealthSyncEnabled
    private let settingsRepository: any SettingsRepository
    private let reminderScheduler: any ReminderScheduler
    private let exportWorkoutsCsv: ExportWorkoutsCsv
    private let clock: AppClock
    private let calendar: Calendar
    private let locale: Locale

    /// - Parameters:
    ///   - calendar: "Bugün"ün haftanın günü ve CSV'nin saat dilimi bundan okunur.
    ///   - locale: CSV'deki egzersiz adlarının dili.
    init(
        gateway: any HealthGateway,
        healthSync: any HealthSyncRepository,
        settingsRepository: any SettingsRepository,
        reminderScheduler: any ReminderScheduler,
        workoutRepository: any WorkoutRepository,
        clock: AppClock,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) {
        self.gateway = gateway
        self.healthSync = healthSync
        setHealthSyncEnabled = SetHealthSyncEnabled(healthSync: healthSync)
        isHealthAvailable = gateway.isAvailable
        authorization = gateway.authorizationStatus()
        self.settingsRepository = settingsRepository
        self.reminderScheduler = reminderScheduler
        exportWorkoutsCsv = ExportWorkoutsCsv(repository: workoutRepository)
        self.clock = clock
        self.calendar = calendar
        self.locale = locale
        settings = settingsRepository.current
    }

    var uiState: SettingsUiState {
        var shown = settings
        if isEnablingReminder { shown.reminder.isEnabled = true }
        return SettingsUiState(
            settings: shown,
            health: healthSection,
            isExporting: isExporting,
            pendingExport: pendingExport,
            message: message
        )
    }

    private var healthSection: HealthSectionUi? {
        guard isHealthAvailable, let storedSyncEnabled else { return nil }
        let isSyncEnabled = updatingSyncTo ?? storedSyncEnabled
        let card: HealthPermissionCard? =
            switch authorization {
            case .authorized: nil
            case .notDetermined: .request
            case .denied: .openSettings
            }
        // Değişiklik sürerken (ör. izin diyaloğu açıkken) kart gösterilmez; sonuç belli olunca karar verilir.
        let showsCard = isSyncEnabled && updatingSyncTo == nil
        return HealthSectionUi(isSyncEnabled: isSyncEnabled, permissionCard: showsCard ? card : nil)
    }

    // Düz olay dağıtımı: karmaşıklık yalnızca case sayısından gelir.
    // swiftlint:disable:next cyclomatic_complexity
    func onEvent(_ event: SettingsUiEvent) {
        switch event {
        case .screenActive: refreshAuthorization()
        case .weightUnitSelected(let unit): settingsRepository.setWeightUnit(unit)
        case .themeSelected(let theme): settingsRepository.setTheme(theme)
        case .defaultRestSelected(let seconds): settingsRepository.setDefaultRestSec(seconds)
        case .weeklyStreakTargetChanged(let days): settingsRepository.setWeeklyStreakTargetDays(days)
        case .reminderToggled(let enabled): toggleReminder(enabled)
        case .reminderDayToggled(let day):
            settingsRepository.updateReminder { reminder in
                var reminder = reminder
                if reminder.days.remove(day) == nil { reminder.days.insert(day) }
                return reminder
            }
        case .reminderTimeChanged(let hour, let minute):
            settingsRepository.updateReminder { reminder in
                var reminder = reminder
                reminder.hour = hour
                reminder.minute = minute
                return reminder
            }
        case .exportTapped: prepareExport()
        case .exportSaved, .exportCancelled, .exportFailed: finishExport(event)
        case .healthSyncToggled(let enabled):
            // Açarken izin henüz sorulmadıysa sorulur; yanıt ne olursa olsun senkron açılır, izin yoksa kart
            // Ayarlar'a yönlendirir.
            updateSync(to: enabled) { [self] in
                if enabled { await requestAuthorizationIfNeeded() }
                return true
            }
        case .grantHealthPermissionTapped:
            updateSync(to: true) { [self] in
                await requestAuthorizationIfNeeded()
                return authorization == .authorized
            }
        case .messageDismissed(let id):
            if message?.id == id { message = nil }
        }
    }

    /// Ayarları izler; çağıran görev iptal edilince döner.
    func observeSettings() async {
        for await settings in settingsRepository.observeSettings() {
            guard !Task.isCancelled else { return }
            self.settings = settings
        }
    }

    /// Senkron anahtarını izler; çağıran görev iptal edilince döner.
    func observeSyncEnabled() async {
        guard isHealthAvailable else { return }
        do {
            for try await enabled in healthSync.observeIsEnabled() {
                storedSyncEnabled = enabled
            }
        } catch {
            guard !Task.isCancelled else { return }
            // Anahtar son okunan değerde kalır; hiç okunamadıysa bölüm gizli kalır.
            Self.logger.error("Could not read the health sync switch: \(String(describing: error), privacy: .public)")
        }
    }

    /// İzin sistem Ayarları'nda verilmişse ve senkron açıksa yeniden senkronlar: çalıştırıcı yalnız anahtar açılınca
    /// veya kuyruğa giriş gelince tetiklenir, izin verilince değil.
    private func refreshAuthorization() {
        let previous = authorization
        authorization = gateway.authorizationStatus()
        if previous != .authorized, authorization == .authorized, storedSyncEnabled == true {
            updateSync(to: true) { true }
        }
    }

    private func requestAuthorizationIfNeeded() async {
        if authorization == .notDetermined {
            await gateway.requestAuthorization()
        }
        authorization = gateway.authorizationStatus()
    }

    /// Senkronu `enabled` yapar; `prepare` (ör. izin isteği) `false` dönerse hiçbir şey yazılmaz. Başka bir değişiklik
    /// sürüyorsa yok sayılır.
    private func updateSync(to enabled: Bool, prepare: @escaping @MainActor () async -> Bool) {
        guard updatingSyncTo == nil else { return }
        updatingSyncTo = enabled
        lastUpdate = Task {
            defer { updatingSyncTo = nil }
            guard await prepare() else { return }
            do {
                try await setHealthSyncEnabled(enabled)
                // Gözlem yetişmeden eski değer bir an görünmesin.
                storedSyncEnabled = enabled
            } catch {
                Self.logger.error(
                    "Could not set health sync to \(enabled): \(String(describing: error), privacy: .public)")
                showMessage(.genericError)
            }
        }
    }

    // MARK: - Hatırlatıcı

    /// Açarken izin istenir (reddedilmişse sorulmaz); izin yoksa hatırlatıcı kapalı kalır ve mesaj gösterilir.
    private func toggleReminder(_ enabled: Bool) {
        guard enabled else {
            settingsRepository.updateReminder { reminder in
                var reminder = reminder
                reminder.isEnabled = false
                return reminder
            }
            return
        }
        guard !isEnablingReminder, !settings.reminder.isEnabled else { return }
        isEnablingReminder = true
        let today = Weekday(rawValue: calendar.component(.weekday, from: clock.now()))
        lastTask = Task {
            defer { isEnablingReminder = false }
            guard await reminderScheduler.requestAuthorization() else {
                showMessage(.notificationPermissionDenied)
                return
            }
            settingsRepository.updateReminder { reminder in
                var reminder = reminder
                reminder.isEnabled = true
                // Gün yoksa hiçbir şey planlanmazdı: bugün seçilir.
                if reminder.days.isEmpty, let today { reminder.days = [today] }
                return reminder
            }
            // Gözlem yetişmeden anahtar bir an kapalı görünmesin.
            settings = settingsRepository.current
        }
    }

    // MARK: - CSV

    /// Dosyayı arka planda hazırlar; hazır olunca ekran kaydetme penceresini açar.
    private func prepareExport() {
        guard !isExporting, pendingExport == nil else { return }
        isExporting = true
        let now = clock.now()
        lastTask = Task { [exportWorkoutsCsv, calendar, locale] in
            defer { isExporting = false }
            do {
                let export = try await exportWorkoutsCsv(timeZone: calendar.timeZone, locale: locale)
                pendingExport = CsvExportFile(
                    fileName: WorkoutCsv.fileName(for: now, timeZone: calendar.timeZone),
                    data: export.data,
                    workoutCount: export.workoutCount
                )
            } catch {
                Self.logger.error("Could not prepare the CSV export: \(String(describing: error), privacy: .public)")
                showMessage(.genericError)
            }
        }
    }

    private func finishExport(_ event: SettingsUiEvent) {
        guard let export = pendingExport else { return }
        pendingExport = nil
        switch event {
        case .exportSaved:
            showMessage(.exported(workoutCount: export.workoutCount))
        case .exportFailed(let description):
            Self.logger.error("Could not save the CSV export: \(description, privacy: .public)")
            showMessage(.genericError)
        default:
            break  // İptal: bildirilecek bir şey yok.
        }
    }

    private func showMessage(_ kind: SettingsMessage.Kind) {
        nextMessageId += 1
        message = SettingsMessage(kind: kind, id: nextMessageId)
    }
}
