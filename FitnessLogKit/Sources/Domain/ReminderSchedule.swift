import Foundation

/// Antrenman hatırlatıcısının ne zaman çalacağı (spec §10). Saf hesap; saat dilimi `calendar`'dan gelir.
///
/// Yaz saati: boşlukta kalan saat boşluk kadar ileri kayar (02:30 → 03:30), iki kez yaşanan saatte ilki kullanılır
/// (Android `nextReminderAt` ile aynı).
public enum ReminderSchedule {
    /// iOS'ta kod bildirim anında çalışamadığı için önceden planlanan günlerin sayısı (Adım 09 kararı). Uygulama bu
    /// süreden uzun açılmazsa hatırlatıcılar durur.
    public static let windowDays = 14

    /// Kesinlikle `now`'dan sonraki ilk hatırlatıcı: seçili ilk günün `hour:minute`'i; hatırlatıcı kapalıysa veya gün
    /// seçilmemişse `nil`.
    public static func nextReminderAt(now: Date, calendar: Calendar, reminder: ReminderSettings) -> Date? {
        // Bugünün saati geçmiş olabilir: son aday bir hafta sonraki aynı gün (bugün + 7).
        reminderDates(now: now, calendar: calendar, reminder: reminder, windowDays: 8).first
    }

    /// Bugünden başlayan `windowDays` takvim gününün (bugün dahil) seçili günlerindeki, kesinlikle `now`'dan sonraki
    /// hatırlatıcılar, artan sırayla. `skipToday`: bugün antrenman başlatıldıysa bugünün hatırlatıcısı atlanır.
    /// Hatırlatıcı kapalıysa veya gün seçilmemişse boş.
    public static func reminderDates(
        now: Date,
        calendar: Calendar,
        reminder: ReminderSettings,
        windowDays: Int = windowDays,
        skipToday: Bool = false
    ) -> [Date] {
        guard reminder.isEnabled, !reminder.days.isEmpty else { return [] }
        return ((skipToday ? 1 : 0)..<windowDays).compactMap { offset -> Date? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: now),
                let weekday = Weekday(rawValue: calendar.component(.weekday, from: day)),
                reminder.days.contains(weekday)
            else { return nil }
            var components = calendar.dateComponents([.year, .month, .day], from: day)
            components.hour = reminder.hour
            components.minute = reminder.minute
            // `date(from:)` yaz saati boşluğunu ileri kaydırır ve tekrarda ilk anı seçer (testlerle sabit).
            guard let date = calendar.date(from: components), date > now else { return nil }
            return date
        }
    }
}
