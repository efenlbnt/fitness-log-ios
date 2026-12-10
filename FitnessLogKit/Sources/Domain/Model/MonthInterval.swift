import Foundation

/// Yerel takvimde yarı açık ay aralığı [ayın 1'i 00:00, sonraki ayın 1'i 00:00) (spec §7).
public enum MonthInterval {
    /// `date`'i içeren ayın aralığı; `end` sonraki ayın başlangıcıdır (aralığa dahil değil).
    ///
    /// Sınırlar `calendar`'ın saat dilimindedir. Ayın 1'inde 00:00 yoksa (DST gece yarısı başlıyorsa) o günün
    /// ilk anı (ör. 01:00) kullanılır, böylece ardışık aylar boşluksuz ve çakışmasız birleşir.
    ///
    /// Not: `DateInterval.contains(_:)` `end`'i de dahil sayar; yarı açık kontrol için `start <= d && d < end`.
    public static func containing(_ date: Date, calendar: Calendar) -> DateInterval {
        guard let interval = calendar.dateInterval(of: .month, for: date) else {
            preconditionFailure("Takvim \(calendar.identifier) ay aralığı hesaplayamadı")
        }
        return interval
    }
}
