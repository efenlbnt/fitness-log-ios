import Domain
import Foundation
import UserNotifications

/// `RestNotificationScheduler`'ın `UNUserNotificationCenter` ile implementasyonu: tek sabit kimlikli bir bekleyen
/// bildirim. Ön planda bastırma `UNUserNotificationCenterDelegate`'in işidir (kompozisyon kökünde atanır).
///
/// Sıra: `schedule`/`cancel` merkezin metotlarını çağrı anında, beklemeden çağırır; merkez istekleri tek bağlantı
/// üzerinden geldiği sırayla işler. Aynı kimlikle `add` bekleyen isteği yerinde değiştirir, bu yüzden `schedule`
/// önce kaldırmaz.
public struct UserNotificationRestScheduler: RestNotificationScheduler {
    static let identifier = "rest-timer"

    private let center: any NotificationCenterClient
    private let clock: AppClock

    public init(clock: AppClock) {
        self.init(center: UNUserNotificationCenter.current(), clock: clock)
    }

    init(center: any NotificationCenterClient, clock: AppClock) {
        self.center = center
        self.clock = clock
    }

    public func requestAuthorizationIfNeeded() async {
        guard await center.authorizationStatus() == .notDetermined else { return }
        // Reddetme veya hata: sayaç bildirimsiz çalışır.
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    public func schedule(at date: Date) {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "rest.notification.title", bundle: .module)
        content.body = String(localized: "rest.notification.body", bundle: .module)
        content.sound = .default
        // Tetik aralığı 0'dan büyük olmalı; geçmişte kalmış bitiş en kısa sürede bildirilir.
        let interval = max(1, date.timeIntervalSince(clock.now()))
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        center.add(UNNotificationRequest(identifier: Self.identifier, content: content, trigger: trigger))
    }

    public func cancel() {
        center.removePendingNotificationRequests(withIdentifiers: [Self.identifier])
        center.removeDeliveredNotifications(withIdentifiers: [Self.identifier])
    }
}

/// Testte fake'lenebilmesi için `UNUserNotificationCenter`'ın kullanılan kısmı.
protocol NotificationCenterClient: Sendable {
    func authorizationStatus() async -> UNAuthorizationStatus
    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
    /// Hatalar (ör. izin yok) yutulur.
    func add(_ request: UNNotificationRequest)
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
    func removeDeliveredNotifications(withIdentifiers identifiers: [String])
    func pendingNotificationIdentifiers() async -> [String]
    func setNotificationCategories(_ categories: Set<UNNotificationCategory>)
}

extension UNUserNotificationCenter: NotificationCenterClient {
    func authorizationStatus() async -> UNAuthorizationStatus {
        await notificationSettings().authorizationStatus
    }

    func add(_ request: UNNotificationRequest) {
        add(request, withCompletionHandler: nil)
    }

    func pendingNotificationIdentifiers() async -> [String] {
        await pendingNotificationRequests().map(\.identifier)
    }
}
