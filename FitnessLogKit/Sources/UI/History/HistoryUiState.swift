import Domain
import Foundation

/// Geçmiş'ten antrenman detayına geçiş rotası.
struct WorkoutDetailRoute: Hashable {
    let workoutId: Int64
}

/// Geçmiş sekmesinin durumu. Tarihler ViewModel'e verilen takvimin saat dilimindedir.
struct HistoryUiState: Equatable {
    /// Takvimde gösterilen ay: yarı açık `[ayın 1'i, sonraki ayın 1'i)`; liste bu ayın antrenmanlarıdır.
    var month: DateInterval
    /// Haftanın ilk gününden başlayarak kısa gün adları (takvimin locale'inden).
    var weekdaySymbols: [String]
    /// Ayın günleri haftalara bölünmüş; her hafta 7 öğe, ay dışındaki dolgu günleri `nil`.
    var weeks: [[CalendarDayUi?]]
    /// İçinde bulunulan aydan sonrası sunulmaz.
    var canGoToNextMonth: Bool
    /// Seçiliyse liste yalnız bu günün (gün başlangıcı) antrenmanlarını gösterir.
    var selectedDay: Date?
    /// Ayın (veya seçili günün) antrenmanları, yeniden eskiye; `nil` = ay henüz yüklenmedi.
    var workouts: [HistoryRowUi]?
    /// Gösterilecek tek seferlik mesaj; kapanınca `.messageDismissed(id:)` gönderilir.
    var message: HistoryMessage?
    /// Ayın okuması hiç değer gelmeden başarısız oldu (`workouts == nil`).
    var loadFailed = false
}

/// Takvimdeki bir gün.
struct CalendarDayUi: Equatable, Identifiable {
    /// Günün başlangıcı.
    let date: Date
    /// Ayın günü (1…31).
    let day: Int
    let isToday: Bool
    /// O gün başlamış en az bir bitmiş antrenman var.
    let hasWorkout: Bool
    let isSelected: Bool

    var id: Date { date }
}

/// Geçmiş listesindeki bir antrenman.
struct HistoryRowUi: Equatable, Identifiable {
    let id: Int64
    /// Adsız antrenmanda `nil` (UI varsayılan başlığı gösterir).
    let name: String?
    let startedAt: Date
    /// Yalnız bitiş zamanı yoksa `nil`.
    let duration: TimeInterval?
    let exerciseCount: Int
    /// Spec §7 hacmi; 0 ise listede gösterilmez.
    let volumeKg: Double
}

/// Geçmiş'in tek seferlik mesajı; her mesaj yeni bir `id` alır, olaylar bu `id`'yi taşır (eski mesajın eylemi
/// yenisini etkilemez).
struct HistoryMessage: Equatable {
    enum Kind: Equatable {
        /// Antrenman silindi; toast "Geri al" sunar.
        case workoutDeleted
        /// Geri alma başarısız oldu (ör. egzersizlerinden biri bu arada kütüphaneden silindi).
        case restoreFailed
        /// Silme başarısız oldu; hiçbir şey silinmedi.
        case genericError
    }

    let kind: Kind
    let id: Int
}

enum HistoryUiEvent {
    /// Önceki ayı gösterir, gün seçimini temizler.
    case previousMonthTapped
    /// Sonraki ayı gösterir, gün seçimini temizler; içinde bulunulan ayda yok sayılır.
    case nextMonthTapped
    /// Listeyi `date` gününe süzer; o gün zaten seçiliyse süzgeci kaldırır.
    case dayTapped(Date)
    /// Tüm ayı yeniden gösterir.
    case dayFilterCleared
    /// Detay ekranının silme isteği: antrenman hemen silinir, kopyası "Geri al" için tutulur.
    case deleteRequested(workoutId: Int64)
    /// `messageId`'li silme mesajı hâlâ güncelse antrenmanı aynı id'lerle geri yükler.
    case undoTapped(messageId: Int)
    /// `id`'li mesaj kapandı (süre, X veya kaydırma); güncel değilse yok sayılır. Silme mesajıysa silme kalıcı olur.
    case messageDismissed(id: Int)
    /// Ekran görünmez oldu (`onDisappear` veya `scenePhase != .active`): mesaj kalkar, silme kalıcı olur.
    case screenHidden
}
