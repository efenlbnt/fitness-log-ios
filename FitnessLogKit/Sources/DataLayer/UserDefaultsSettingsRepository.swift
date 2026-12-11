import Domain
import Foundation
import Synchronization

/// `SettingsRepository`'nin `UserDefaults` implementasyonu; sözleşme protokolün doc-comment'indedir.
///
/// Her alan ayrı anahtardadır: bozuk tip, bilinmeyen enum ham değeri veya eksik anahtar yalnız o alanı varsayılana
/// düşürür; hatırlatıcı günlerinde geçersiz ham değerler atlanır. Okunan ve yazılan ayarlar `UserSettings.coerced()`
/// ile sınıra çekilir.
///
/// Gözlem `GRDBHealthSyncRepository`'deki anahtarla aynı yaklaşımdır: değişiklikleri abonelere yazan metot kendisi
/// yayar, bu yüzden uygulamada **tek örnek** paylaşılmalıdır; başka örneğin veya sürecin yazması gözlemlenmez.
public final class UserDefaultsSettingsRepository: SettingsRepository {
    enum Key {
        static let weightUnit = "settings.weightUnit"
        static let theme = "settings.theme"
        static let defaultRestSec = "settings.defaultRestSec"
        static let weeklyStreakTargetDays = "settings.weeklyStreakTargetDays"
        static let reminderEnabled = "settings.reminder.enabled"
        static let reminderDays = "settings.reminder.days"
        static let reminderHour = "settings.reminder.hour"
        static let reminderMinute = "settings.reminder.minute"
    }

    private struct Subscribers {
        var nextId = 0
        var continuations: [Int: AsyncStream<UserSettings>.Continuation] = [:]
    }

    /// `UserDefaults` `Sendable` işaretli değil ama Apple'a göre iş parçacığı güvenli; burada ayrıca her erişim
    /// `subscribers` kilidi altında.
    nonisolated(unsafe) private let defaults: UserDefaults
    /// Ayarların okunması/yazılması ve abonelere yayın bu kilit altında: oku-dönüştür-yaz atomiktir, yeni abone
    /// kaçırdığı bir değişiklik olmadan güncel değeri alır ve yayın sırası yazma sırasıdır.
    private let subscribers = Mutex(Subscribers())

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public var current: UserSettings {
        subscribers.withLock { _ in read() }
    }

    public func observeSettings() -> AsyncStream<UserSettings> {
        let (stream, continuation) = AsyncStream<UserSettings>.makeStream()
        let id = subscribers.withLock { state in
            continuation.yield(read())
            let id = state.nextId
            state.nextId += 1
            state.continuations[id] = continuation
            return id
        }
        // Abone ayrı görevde kaldırılır: `update` kilidi tutarken `yield` ediyor; sonlanma işleyicisinde kilidi senkron
        // almak kilitleri ters sırada alıp kilitlenebilir (bkz. `GRDBHealthSyncRepository.observeIsEnabled`).
        continuation.onTermination = { [weak self] _ in
            Task { self?.subscribers.withLock { _ = $0.continuations.removeValue(forKey: id) } }
        }
        return stream
    }

    public func setWeightUnit(_ unit: WeightUnit) {
        update { $0.weightUnit = unit }
    }

    public func setTheme(_ theme: AppTheme) {
        update { $0.theme = theme }
    }

    public func setDefaultRestSec(_ seconds: Int) {
        update { $0.defaultRestSec = seconds }
    }

    public func setWeeklyStreakTargetDays(_ days: Int) {
        update { $0.weeklyStreakTargetDays = days }
    }

    public func updateReminder(_ transform: (ReminderSettings) -> ReminderSettings) {
        update { $0.reminder = transform($0.reminder) }
    }

    /// Kilit altında oku-dönüştür-yaz; sonuç (coerce sonrası) öncekinden farklıysa yazar ve yayar.
    private func update(_ change: (inout UserSettings) -> Void) {
        subscribers.withLock { state in
            let old = read()
            var new = old
            change(&new)
            new = new.coerced()
            guard new != old else { return }
            write(new)
            for continuation in state.continuations.values {
                continuation.yield(new)
            }
        }
    }

    /// Yalnızca kilit altında çağrılır.
    private func read() -> UserSettings {
        let fallback = UserSettings()
        let fallbackReminder = fallback.reminder
        let days = (defaults.array(forKey: Key.reminderDays) ?? []).compactMap { value in
            (value as? Int).flatMap(Weekday.init(rawValue:))
        }
        return UserSettings(
            weightUnit: value(Key.weightUnit, as: String.self).flatMap(WeightUnit.init(rawValue:))
                ?? fallback.weightUnit,
            theme: value(Key.theme, as: String.self).flatMap(AppTheme.init(rawValue:)) ?? fallback.theme,
            defaultRestSec: value(Key.defaultRestSec, as: Int.self) ?? fallback.defaultRestSec,
            weeklyStreakTargetDays: value(Key.weeklyStreakTargetDays, as: Int.self)
                ?? fallback.weeklyStreakTargetDays,
            reminder: ReminderSettings(
                isEnabled: value(Key.reminderEnabled, as: Bool.self) ?? fallbackReminder.isEnabled,
                days: Set(days),
                hour: value(Key.reminderHour, as: Int.self) ?? fallbackReminder.hour,
                minute: value(Key.reminderMinute, as: Int.self) ?? fallbackReminder.minute
            )
        ).coerced()
    }

    /// Yalnızca kilit altında çağrılır. Tüm alanlar yazılır; bozuk bir alan böylece okunan varsayılanıyla onarılır.
    private func write(_ settings: UserSettings) {
        defaults.set(settings.weightUnit.rawValue, forKey: Key.weightUnit)
        defaults.set(settings.theme.rawValue, forKey: Key.theme)
        defaults.set(settings.defaultRestSec, forKey: Key.defaultRestSec)
        defaults.set(settings.weeklyStreakTargetDays, forKey: Key.weeklyStreakTargetDays)
        defaults.set(settings.reminder.isEnabled, forKey: Key.reminderEnabled)
        defaults.set(settings.reminder.days.sorted().map(\.rawValue), forKey: Key.reminderDays)
        defaults.set(settings.reminder.hour, forKey: Key.reminderHour)
        defaults.set(settings.reminder.minute, forKey: Key.reminderMinute)
    }

    private func value<T>(_ key: String, as type: T.Type) -> T? {
        defaults.object(forKey: key) as? T
    }
}
