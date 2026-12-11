/// Kullanıcı ayarları (spec §10). Varsayılanlar, kullanıcı hiçbir şeyi değiştirmeden önceki değerlerdir. Uygulama dili
/// burada değil (iOS'un uygulama başına dil ayarı); Sağlık senkron anahtarı `HealthSyncRepository`'de.
public struct UserSettings: Sendable, Hashable {
    /// Ayarlar ekranında sunulan varsayılan dinlenme seçenekleri, saniye; `0` = kapalı.
    public static let defaultRestOptions = [0, 30, 45, 60, 90, 120, 150, 180, 240, 300]
    /// Saklanan varsayılan dinlenmenin geçerli aralığı (Android ile aynı); dışındaki değerler sınıra çekilir.
    public static let defaultRestSecRange = 0...600

    public var weightUnit: WeightUnit
    public var theme: AppTheme
    /// Egzersizin kendi dinlenmesi yokken set tamamlanınca başlayan dinlenme, saniye; `0` = dinlenme yok.
    public var defaultRestSec: Int
    /// Haftalık serinin hedefi: bir haftanın sayılması için gereken farklı antrenman günü
    /// (`WeeklyProgress.streakTargetDaysRange`).
    public var weeklyStreakTargetDays: Int
    public var reminder: ReminderSettings

    public init(
        weightUnit: WeightUnit = .kg,
        theme: AppTheme = .system,
        defaultRestSec: Int = RestTimerState.defaultRestSec,
        weeklyStreakTargetDays: Int = WeeklyProgress.defaultStreakTargetDays,
        reminder: ReminderSettings = ReminderSettings()
    ) {
        self.weightUnit = weightUnit
        self.theme = theme
        self.defaultRestSec = defaultRestSec
        self.weeklyStreakTargetDays = weeklyStreakTargetDays
        self.reminder = reminder
    }
}
