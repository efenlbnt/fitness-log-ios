import Domain
import Foundation
import OSLog
import Observation

/// Ayarlar ekranının ViewModel'i; şimdilik yalnız sağlık senkronu bölümü (spec §9 "Ayarlar UI").
///
/// İzin durumu gözlenemez: ekran her göründüğünde ve uygulama her öne geldiğinde (`.screenActive`) yeniden okunur.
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

    /// Son başlatılan anahtar değişikliği; testler bekleyebilsin diye okunabilir.
    @ObservationIgnored private(set) var lastUpdate: Task<Void, Never>?

    private let isHealthAvailable: Bool
    private let gateway: any HealthGateway
    private let healthSync: any HealthSyncRepository
    private let setHealthSyncEnabled: SetHealthSyncEnabled

    init(gateway: any HealthGateway, healthSync: any HealthSyncRepository) {
        self.gateway = gateway
        self.healthSync = healthSync
        setHealthSyncEnabled = SetHealthSyncEnabled(healthSync: healthSync)
        isHealthAvailable = gateway.isAvailable
        authorization = gateway.authorizationStatus()
    }

    var uiState: SettingsUiState {
        SettingsUiState(health: healthSection, message: message)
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

    func onEvent(_ event: SettingsUiEvent) {
        switch event {
        case .screenActive:
            refreshAuthorization()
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
                nextMessageId += 1
                message = SettingsMessage(kind: .genericError, id: nextMessageId)
            }
        }
    }
}
