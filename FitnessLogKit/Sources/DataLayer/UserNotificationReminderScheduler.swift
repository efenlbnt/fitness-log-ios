import Domain
import Foundation
import UserNotifications

/// `ReminderScheduler`'ın `UNUserNotificationCenter` ile implementasyonu. Her hatırlatıcı tekil bir bildirimdir;
/// kimliği `identifierPrefix` + anın ISO 8601 hali, kategorisi `categoryIdentifier`. Değiştirirken yalnızca bu
/// önekli bekleyen bildirimler kaldırılır (dinlenme bildirimine dokunulmaz).
///
/// Tetik, anın kendisine kalan süredir (`UNTimeIntervalNotificationTrigger`): takvim tetiği yaz saatinde iki kez
/// yaşanan saati ayırt edemez. Saat veya saat dilimi değişince yeniden kurmak çağıranın işidir.
public struct UserNotificationReminderScheduler: ReminderScheduler {
    static let identifierPrefix = "workout-reminder-"
    static let categoryIdentifier = "workout-reminder"

    private let center: any NotificationCenterClient
    private let clock: AppClock

    public init(clock: AppClock) {
        self.init(center: UNUserNotificationCenter.current(), clock: clock)
    }

    init(center: any NotificationCenterClient, clock: AppClock) {
        self.center = center
        self.clock = clock
    }

    public func authorizationStatus() async -> NotificationAuthorizationStatus {
        switch await center.authorizationStatus() {
        case .notDetermined: .notDetermined
        case .denied: .denied
        default: .authorized  // .authorized, .provisional, .ephemeral (App Clip)
        }
    }

    public func requestAuthorization() async -> Bool {
        if await authorizationStatus() == .notDetermined {
            // Hata reddetme sayılır.
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
        return await authorizationStatus() == .authorized
    }

    public func replaceReminders(at dates: [Date]) async {
        let stale = await center.pendingNotificationIdentifiers().filter { $0.hasPrefix(Self.identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: stale)
        guard !dates.isEmpty else { return }
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Self.categoryIdentifier, actions: [], intentIdentifiers: [])
        ])
        let now = clock.now()
        for date in dates where date > now {
            let content = UNMutableNotificationContent()
            content.title = String(localized: "reminder.notification.title", bundle: .module)
            content.body = String(localized: "reminder.notification.body", bundle: .module)
            content.sound = .default
            content.categoryIdentifier = Self.categoryIdentifier
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: date.timeIntervalSince(now), repeats: false)
            let identifier = Self.identifierPrefix + date.ISO8601Format()
            center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        }
    }
}
