/// Bildirim izninin durumu.
public enum NotificationAuthorizationStatus: Sendable, Hashable {
    /// Henüz sorulmadı.
    case notDetermined
    /// Kullanıcı reddetti; yalnızca sistem ayarlarından açılabilir.
    case denied
    case authorized
}
