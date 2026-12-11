/// Kullanıcı ayarlarının deposu (spec §10). Bozuk veya eksik alan tek tek varsayılanına düşer; aralık dışı değerler
/// (`UserSettings.defaultRestSecRange`, `WeeklyProgress.streakTargetDaysRange`, saat 0–23, dakika 0–59) hem
/// yazarken hem okurken sınıra çekilir.
///
/// Yazma ve okuma senkrondur (küçük, yerel depo): açılışta tema `current`'tan, ilk kare çizilmeden okunur.
public protocol SettingsRepository: Sendable {
    /// Şu anki ayarlar.
    var current: UserSettings { get }

    /// Önce şu anki ayarları, sonra her değişiklikten sonraki ayarları yayar; aynı değeri art arda yaymaz.
    func observeSettings() -> AsyncStream<UserSettings>

    func setWeightUnit(_ unit: WeightUnit)
    func setTheme(_ theme: AppTheme)
    func setDefaultRestSec(_ seconds: Int)
    func setWeeklyStreakTargetDays(_ days: Int)
    /// Saklanan hatırlatıcıyı `transform`'un sonucuyla atomik olarak değiştirir.
    func updateReminder(_ transform: (ReminderSettings) -> ReminderSettings)
}
