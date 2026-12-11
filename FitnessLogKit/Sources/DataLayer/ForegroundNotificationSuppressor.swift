import UserNotifications

/// Uygulama ön plandayken dinlenme bildirimini göstermez (ön planda sayaç banner'ı zaten görünür, spec §5); diğer
/// bildirimler (hatırlatıcı) ön planda da gösterilir. Kompozisyon kökü `UNUserNotificationCenter.delegate`'e atar ve
/// (delegate zayıf tutulduğu için) saklar.
public final class ForegroundNotificationSuppressor: NSObject, UNUserNotificationCenterDelegate, Sendable {
    override public init() {
        super.init()
    }

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        Self.presentationOptions(forIdentifier: notification.request.identifier)
    }

    static func presentationOptions(forIdentifier identifier: String) -> UNNotificationPresentationOptions {
        identifier == UserNotificationRestScheduler.identifier ? [] : [.banner, .sound, .list]
    }
}
