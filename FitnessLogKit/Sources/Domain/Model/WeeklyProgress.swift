import Foundation

/// Bir haftanın toplam hacmi.
public struct WeekVolume: Sendable, Hashable {
    /// Haftanın ilk gününün ilk anı.
    public var weekStart: Date
    /// O haftadaki antrenmanların `totalVolumeKg` toplamı; antrenman yoksa 0.
    public var volumeKg: Double

    public init(weekStart: Date, volumeKg: Double) {
        self.weekStart = weekStart
        self.volumeKg = volumeKg
    }
}

/// Haftalık seri (spec §8).
public struct WeeklyStreak: Sendable, Hashable {
    /// İçinde bulunulan haftadan geriye sayılan, her biri en az `targetDays` farklı antrenman günü olan ardışık hafta
    /// sayısı. İçinde bulunulan hafta hedefe ulaşınca sayılır; ulaşana kadar seriyi bozmadan atlanır.
    public var weeks: Int
    /// İçinde bulunulan haftadaki farklı antrenman günü (ör. "2/4" için 2).
    public var daysThisWeek: Int
    /// Haftanın sayılması için gereken farklı antrenman günü (ör. "2/4" için 4).
    public var targetDays: Int

    public init(weeks: Int, daysThisWeek: Int, targetDays: Int) {
        self.weeks = weeks
        self.daysThisWeek = daysThisWeek
        self.targetDays = targetDays
    }
}

/// İçinde bulunulan haftanın özeti.
public struct WeekSummary: Sendable, Hashable {
    public var workoutCount: Int
    /// Bu haftaki antrenmanların `totalVolumeKg` toplamı.
    public var volumeKg: Double

    public init(workoutCount: Int, volumeKg: Double) {
        self.workoutCount = workoutCount
        self.volumeKg = volumeKg
    }
}

/// Hafta bazlı ilerleme hesapları (spec §8), bitmiş antrenmanların listesi üzerinden, bellekte.
///
/// Antrenman `startedAt`'inin `calendar`'daki (saat dilimi dahil) gününe ve o günü içeren haftaya aittir. Hafta
/// `calendar.firstWeekday` ile başlar (Geçmiş takvimiyle aynı takvim verilmeli).
public enum WeeklyProgress {
    /// `volumes`'taki hafta sayısı (içinde bulunulan hafta dahil).
    public static let volumeWeekCount = 12
    /// Haftalık seri hedefinin varsayılanı (ayar Adım 09'da gelir).
    public static let defaultStreakTargetDays = 4
    /// Haftalık seri hedefinin geçerli aralığı.
    public static let streakTargetDaysRange = 1...7

    /// `date`'i içeren haftanın ilk gününün ilk anı.
    public static func weekStart(of date: Date, calendar: Calendar) -> Date {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: date) else {
            preconditionFailure("Takvim \(calendar.identifier) hafta aralığı hesaplayamadı")
        }
        return interval.start
    }

    /// `now`'ı içeren haftayla biten son `volumeWeekCount` haftanın toplam hacmi, eskiden yeniye; antrenmansız
    /// haftalar 0 ile.
    public static func volumes(of workouts: [Workout], now: Date, calendar: Calendar) -> [WeekVolume] {
        let volumeByWeek = Dictionary(grouping: workouts) { weekStart(of: $0.startedAt, calendar: calendar) }
            .mapValues { inWeek in inWeek.reduce(0) { $0 + $1.totalVolumeKg } }
        var week = weekStart(of: now, calendar: calendar)
        var volumes: [WeekVolume] = []
        for _ in 0..<volumeWeekCount {
            volumes.append(WeekVolume(weekStart: week, volumeKg: volumeByWeek[week] ?? 0))
            week = previousWeekStart(before: week, calendar: calendar)
        }
        return volumes.reversed()
    }

    /// `now` itibarıyla `targetDays` farklı gün isteyen haftalık seri. Aynı gün iki antrenman tek gün sayılır.
    /// `targetDays` `streakTargetDaysRange` içinde olmalıdır.
    public static func streak(
        of workouts: [Workout], now: Date, calendar: Calendar, targetDays: Int = defaultStreakTargetDays
    ) -> WeeklyStreak {
        precondition(streakTargetDaysRange.contains(targetDays), "Geçersiz seri hedefi: \(targetDays)")
        let days = Set(workouts.map { calendar.startOfDay(for: $0.startedAt) })
        let daysByWeek = Dictionary(grouping: days) { weekStart(of: $0, calendar: calendar) }.mapValues(\.count)
        let currentWeek = weekStart(of: now, calendar: calendar)
        let daysThisWeek = daysByWeek[currentWeek] ?? 0
        var weeks = daysThisWeek >= targetDays ? 1 : 0
        var week = previousWeekStart(before: currentWeek, calendar: calendar)
        while daysByWeek[week] ?? 0 >= targetDays {
            weeks += 1
            week = previousWeekStart(before: week, calendar: calendar)
        }
        return WeeklyStreak(weeks: weeks, daysThisWeek: daysThisWeek, targetDays: targetDays)
    }

    /// `now`'ı içeren haftada başlamış antrenmanların sayısı ve toplam hacmi.
    public static func thisWeek(of workouts: [Workout], now: Date, calendar: Calendar) -> WeekSummary {
        let currentWeek = weekStart(of: now, calendar: calendar)
        let inWeek = workouts.filter { weekStart(of: $0.startedAt, calendar: calendar) == currentWeek }
        return WeekSummary(workoutCount: inWeek.count, volumeKg: inWeek.reduce(0) { $0 + $1.totalVolumeKg })
    }

    /// `weekStart`'tan önceki haftanın başlangıcı: bir önceki günün haftası (DST'de gün 23/25 saat olsa da doğru).
    private static func previousWeekStart(before weekStart: Date, calendar: Calendar) -> Date {
        guard let previousDay = calendar.date(byAdding: .day, value: -1, to: weekStart) else {
            preconditionFailure("Takvim \(calendar.identifier) tarih ekleyemedi")
        }
        return self.weekStart(of: previousDay, calendar: calendar)
    }
}
