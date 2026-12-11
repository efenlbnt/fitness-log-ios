/// Sağlık uygulamasına antrenman **yazma** izninin durumu (spec §9; okuma izni istenmez).
public enum HealthAuthorizationStatus: Sendable, Hashable {
    /// Henüz sorulmadı.
    case notDetermined
    /// Kullanıcı reddetti; yalnızca sistem ayarlarından açılabilir.
    case denied
    case authorized
}
