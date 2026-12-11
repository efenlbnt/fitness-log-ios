import Domain
import Foundation

/// Ayarlar ekranının durumu.
struct SettingsUiState: Equatable {
    /// Saklanan ayarlar; `nil` = ayar deposu yok (preview), ayar bölümleri gösterilmez.
    var settings: UserSettings?
    /// Sağlık bölümü; `nil` = gizli (cihaz sağlık verisini desteklemiyor veya anahtar henüz okunmadı).
    var health: HealthSectionUi?
    /// CSV hazırlanıyor: dışa aktarma satırı devre dışı.
    var isExporting = false
    /// Kaydedilmeye hazır CSV: ekran kaydetme penceresini açar, sonucu `.exportSaved` / `.exportCancelled` /
    /// `.exportFailed` ile bildirir.
    var pendingExport: CsvExportFile?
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

/// Kullanıcının kaydedeceği CSV dosyası (spec §10).
struct CsvExportFile: Equatable {
    /// Önerilen dosya adı (`WorkoutCsv.fileName`).
    let fileName: String
    /// BOM'lu UTF-8 içerik.
    let data: Data
    /// 0 ise dosyada yalnızca başlık vardır.
    let workoutCount: Int
}

struct SettingsMessage: Equatable {
    enum Kind: Equatable {
        /// Sağlık anahtarı yazılamadı veya dışa aktarma başarısız oldu.
        case genericError
        /// CSV kaydedildi; `workoutCount` 0 ise dosyada yalnızca başlık var.
        case exported(workoutCount: Int)
        /// Hatırlatıcı açılırken bildirim izni verilmedi: mesajın eylemi sistem Ayarları'nı açar.
        case notificationPermissionDenied
    }

    let kind: Kind
    let id: Int
}

enum SettingsUiEvent: Equatable {
    /// Ekran göründü veya uygulama öne geldi: sağlık izni ekran dışında (sistem Ayarları'nda) değişmiş olabilir.
    case screenActive
    case weightUnitSelected(WeightUnit)
    case themeSelected(AppTheme)
    /// Saniye; `0` = dinlenme yok.
    case defaultRestSelected(Int)
    case weeklyStreakTargetChanged(Int)
    /// Açarken önce bildirim izni istenir: verilirse açılır (gün seçili değilse bugün seçilir), verilmezse kapalı
    /// kalır ve mesaj gösterilir.
    case reminderToggled(Bool)
    case reminderDayToggled(Weekday)
    case reminderTimeChanged(hour: Int, minute: Int)
    /// "CSV olarak dışa aktar": dosya hazırlanır, sonra kaydetme penceresi açılır.
    case exportTapped
    case exportSaved
    case exportCancelled
    /// Dosya yazılamadı; açıklama yalnızca log içindir.
    case exportFailed(String)
    case healthSyncToggled(Bool)
    /// Kartta "İzin ver" (yalnız izin henüz sorulmadıysa sunulur).
    case grantHealthPermissionTapped
    case messageDismissed(id: Int)
}
