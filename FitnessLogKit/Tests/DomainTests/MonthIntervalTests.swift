import Foundation
import Testing

@testable import Domain

struct MonthIntervalTests {
    private func calendar(_ timeZoneId: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: timeZoneId))
        return calendar
    }

    /// Beklenen anlar uygulamadan bağımsız olsun diye UTC bileşenleriyle kurulur.
    private func utc(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) throws -> Date {
        try #require(
            calendar("UTC").date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))
        )
    }

    @Test func januaryInIstanbul() throws {
        let interval = MonthInterval.containing(try utc(2025, 1, 15, 12), calendar: try calendar("Europe/Istanbul"))

        #expect(interval.start == (try utc(2024, 12, 31, 21)))
        #expect(interval.end == (try utc(2025, 1, 31, 21)))
    }

    @Test func decemberEndsAtStartOfNextYear() throws {
        let interval = MonthInterval.containing(try utc(2024, 12, 20), calendar: try calendar("Europe/Istanbul"))

        #expect(interval.start == (try utc(2024, 11, 30, 21)))
        #expect(interval.end == (try utc(2024, 12, 31, 21)))
    }

    @Test(arguments: [(2024, 29), (2023, 28), (2000, 29), (1900, 28)])
    func februaryLength(year: Int, days: Int) throws {
        let interval = MonthInterval.containing(try utc(year, 2, 10), calendar: try calendar("UTC"))

        #expect(interval.start == (try utc(year, 2, 1)))
        #expect(interval.end == (try utc(year, 3, 1)))
        #expect(interval.duration == TimeInterval(days * 86_400))
    }

    @Test func boundariesUseLocalTimeZoneNotUtc() throws {
        let istanbul = try calendar("Europe/Istanbul")
        // 31 Ocak 23:30 İstanbul = 20:30Z → Ocak; 1 Şubat 00:30 İstanbul = 31 Ocak 21:30Z → Şubat.
        let lateJanuary = MonthInterval.containing(try utc(2025, 1, 31, 20, 30), calendar: istanbul)
        let earlyFebruary = MonthInterval.containing(try utc(2025, 1, 31, 21, 30), calendar: istanbul)

        #expect(lateJanuary.end == (try utc(2025, 1, 31, 21)))
        #expect(earlyFebruary.start == (try utc(2025, 1, 31, 21)))
    }

    @Test func startBelongsToMonthAndEndToNextMonth() throws {
        let istanbul = try calendar("Europe/Istanbul")
        let february = MonthInterval.containing(try utc(2025, 2, 10), calendar: istanbul)

        #expect(MonthInterval.containing(february.start, calendar: istanbul) == february)
        #expect(MonthInterval.containing(february.end.addingTimeInterval(-0.001), calendar: istanbul) == february)
        #expect(MonthInterval.containing(february.end, calendar: istanbul).start == february.end)
    }

    @Test func monthWithSpringForwardIsOneHourShorter() throws {
        // New York 10 Mart 2024'te 02:00 → 03:00 (EST -5 → EDT -4).
        let interval = MonthInterval.containing(try utc(2024, 3, 15), calendar: try calendar("America/New_York"))

        #expect(interval.start == (try utc(2024, 3, 1, 5)))
        #expect(interval.end == (try utc(2024, 4, 1, 4)))
        #expect(interval.duration == TimeInterval(31 * 86_400 - 3_600))
    }

    @Test func monthWithFallBackIsOneHourLonger() throws {
        // New York 3 Kasım 2024'te 02:00 → 01:00 (EDT -4 → EST -5).
        let interval = MonthInterval.containing(try utc(2024, 11, 15), calendar: try calendar("America/New_York"))

        #expect(interval.start == (try utc(2024, 11, 1, 4)))
        #expect(interval.end == (try utc(2024, 12, 1, 5)))
        #expect(interval.duration == TimeInterval(30 * 86_400 + 3_600))
    }

    @Test func istanbulHistoricalDstMonth() throws {
        // İstanbul 27 Mart 2016'da 03:00 → 04:00 (EET +2 → EEST +3).
        let interval = MonthInterval.containing(try utc(2016, 3, 15), calendar: try calendar("Europe/Istanbul"))

        #expect(interval.start == (try utc(2016, 2, 29, 22)))
        #expect(interval.end == (try utc(2016, 3, 31, 21)))
    }

    @Test func monthStartingInSkippedMidnightStartsAtFirstInstantOfDay() throws {
        // Havana 1 Nisan 2012'de 00:00 → 01:00 (CST -5 → CDT -4): 00:00 yok, ayın ilk anı 01:00 CDT = 05:00Z.
        let havana = try calendar("America/Havana")
        let april = MonthInterval.containing(try utc(2012, 4, 15), calendar: havana)
        let march = MonthInterval.containing(try utc(2012, 3, 15), calendar: havana)

        #expect(april.start == (try utc(2012, 4, 1, 5)))
        #expect(march.end == april.start)
    }
}
