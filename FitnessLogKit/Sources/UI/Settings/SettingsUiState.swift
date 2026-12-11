/// Ayarlar ekranının durumu.
struct SettingsUiState: Equatable {
    /// Sağlık bölümü; `nil` = gizli (cihaz sağlık verisini desteklemiyor veya anahtar henüz okunmadı).
    var health: HealthSectionUi?
    /// Gösterilecek tek seferlik mesaj; kapanınca `.messageDismissed(id:)` gönderilir.
    var message: SettingsMessage?
}

/// Ayarlar'daki sağlık bölümü (spec §9 "Ayarlar UI").
struct HealthSectionUi: Equatable {
    var isSyncEnabled: Bool
    /// Senkron açık ama yazma izni yok: "İzin gerekli" kartı; `nil` = kart yok.
    var permissionCard: HealthPermissionCard?
}

/// "İzin gerekli" kartının sunduğu yol.
enum HealthPermissionCard: Equatable {
    /// İzin henüz sorulmadı: kart "İzin ver" sunar (sistem diyaloğu).
    case request
    /// İzin reddedildi: iOS bir daha sormaz, kart sistem Ayarları'na yönlendirir.
    case openSettings
}

struct SettingsMessage: Equatable {
    enum Kind: Equatable {
        /// Ayar yazılamadı; anahtar eski değerinde kaldı.
        case genericError
    }

    let kind: Kind
    let id: Int
}

enum SettingsUiEvent: Equatable {
    /// Ekran göründü veya uygulama öne geldi: sağlık izni ekran dışında (sistem Ayarları'nda) değişmiş olabilir.
    case screenActive
    case healthSyncToggled(Bool)
    /// Kartta "İzin ver" (yalnız izin henüz sorulmadıysa sunulur).
    case grantHealthPermissionTapped
    case messageDismissed(id: Int)
}
