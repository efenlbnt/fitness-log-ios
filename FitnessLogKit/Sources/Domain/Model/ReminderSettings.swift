/// Haftanın günü; ham değer `Calendar`'ın `.weekday` bileşeniyle aynıdır (1 = pazar … 7 = cumartesi).
public enum Weekday: Int, Sendable, Hashable, CaseIterable, Comparable {
    case sunday = 1
    case monday
    case tuesday
    case wednesday
    case thursday
    case friday
    case saturday

    public static func < (lhs: Weekday, rhs: Weekday) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// Antrenman hatırlatıcısı (spec §10): seçili her günde yerel saatle `hour:minute`'te bildirim; o gün antrenman
/// başlatıldıysa atlanır. Yalnızca `isEnabled` ve `days` boş değilken planlanır.
public struct ReminderSettings: Sendable, Hashable {
    public static let defaultHour = 18
    public static let defaultMinute = 0

    public var isEnabled: Bool
    public var days: Set<Weekday>
    /// 0–23.
    public var hour: Int
    /// 0–59.
    public var minute: Int

    public init(
        isEnabled: Bool = false,
        days: Set<Weekday> = [],
        hour: Int = defaultHour,
        minute: Int = defaultMinute
    ) {
        self.isEnabled = isEnabled
        self.days = days
        self.hour = hour
        self.minute = minute
    }
}
