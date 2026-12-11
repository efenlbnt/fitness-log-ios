import Foundation

/// Hatırlatıcı testleri için verilen saat dilimindeki Gregoryen takvim ve yerel tarih-saat ayrıştırıcı.
struct ReminderTestCalendar {
    let calendar: Calendar

    init(_ timeZoneIdentifier: String) {
        var calendar = Calendar(identifier: .gregorian)
        guard let timeZone = TimeZone(identifier: timeZoneIdentifier) else {
            preconditionFailure("Bilinmeyen saat dilimi \(timeZoneIdentifier)")
        }
        calendar.timeZone = timeZone
        self.calendar = calendar
    }

    /// "yyyy-MM-ddTHH:mm[:ss]" yerel zamanı bu saat diliminde; boşlukta/tekrarda `Calendar.date(from:)` kuralı.
    func at(_ local: String) -> Date {
        let parts = local.split(whereSeparator: { "-T:".contains($0) }).compactMap { Int($0) }
        let components = DateComponents(
            year: parts[0], month: parts[1], day: parts[2], hour: parts[3], minute: parts[4],
            second: parts.count > 5 ? parts[5] : 0)
        guard let date = calendar.date(from: components) else { preconditionFailure("Geçersiz tarih \(local)") }
        return date
    }

    /// `date`'in bu saat dilimindeki UTC farkı, saat.
    func offsetHours(_ date: Date) -> Int {
        calendar.timeZone.secondsFromGMT(for: date) / 3600
    }
}
