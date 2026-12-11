import Domain
import Foundation
import Testing

/// 2026-12-07 pazartesidir. Berlin 2026-03-29'da 02:00–03:00'ı atlar, 2026-10-25'te 02:00–03:00'ı iki kez yaşar.
struct ReminderScheduleTests {
    private let istanbul = ReminderTestCalendar("Europe/Istanbul")
    private let berlin = ReminderTestCalendar("Europe/Berlin")

    private func reminder(_ days: Weekday..., hour: Int = 18, minute: Int = 0) -> ReminderSettings {
        ReminderSettings(isEnabled: true, days: Set(days), hour: hour, minute: minute)
    }

    private func next(_ now: Date, _ zone: ReminderTestCalendar, _ reminder: ReminderSettings) -> Date? {
        ReminderSchedule.nextReminderAt(now: now, calendar: zone.calendar, reminder: reminder)
    }

    @Test func disabledIsNil() {
        var settings = reminder(.monday)
        settings.isEnabled = false

        #expect(next(istanbul.at("2026-12-07T10:00"), istanbul, settings) == nil)
        #expect(
            ReminderSchedule.reminderDates(
                now: istanbul.at("2026-12-07T10:00"), calendar: istanbul.calendar,
                reminder: settings
            ).isEmpty)
    }

    @Test func noDaysIsNil() {
        #expect(next(istanbul.at("2026-12-07T10:00"), istanbul, reminder()) == nil)
    }

    @Test func selectedTodayBeforeTimeIsToday() {
        #expect(next(istanbul.at("2026-12-07T10:00"), istanbul, reminder(.monday)) == istanbul.at("2026-12-07T18:00"))
    }

    @Test(arguments: ["2026-12-07T18:00", "2026-12-07T18:00:01"])
    func selectedTodayAtOrAfterTimeIsNextWeek(now: String) {
        #expect(next(istanbul.at(now), istanbul, reminder(.monday)) == istanbul.at("2026-12-14T18:00"))
    }

    @Test func severalDaysIsNearestSelectedDay() {
        let next = next(istanbul.at("2026-12-07T19:00"), istanbul, reminder(.monday, .wednesday, .friday))

        #expect(next == istanbul.at("2026-12-09T18:00"))
    }

    @Test func wrapsAroundTheWeek() {
        let next = next(istanbul.at("2026-12-12T09:00"), istanbul, reminder(.monday, .wednesday))

        #expect(next == istanbul.at("2026-12-14T18:00"))
    }

    @Test func dayAndTimeAreInTheCalendarsTimeZone() {
        // Pazar 22:30 UTC, İstanbul'da (UTC+3) pazartesi 01:30'dur.
        let now = ReminderTestCalendar("UTC").at("2026-12-06T22:30")

        #expect(next(now, istanbul, reminder(.monday, .sunday, hour: 7)) == istanbul.at("2026-12-07T07:00"))
    }

    @Test func daylightSavingGapMovesForward() throws {
        let next = try #require(next(berlin.at("2026-03-28T12:00"), berlin, reminder(.sunday, hour: 2, minute: 30)))

        #expect(next == berlin.at("2026-03-29T03:30"))
        #expect(berlin.calendar.component(.hour, from: next) == 3)
        #expect(berlin.offsetHours(next) == 2)
    }

    @Test func daylightSavingOverlapUsesFirstOccurrence() throws {
        let next = try #require(next(berlin.at("2026-10-24T12:00"), berlin, reminder(.sunday, hour: 2, minute: 30)))

        #expect(
            berlin.calendar.dateComponents([.day, .hour, .minute], from: next)
                == DateComponents(day: 25, hour: 2, minute: 30))
        #expect(berlin.offsetHours(next) == 2)
    }

    @Test func keepsLocalTimeAcrossDaylightSavingChange() {
        // Yaz saatine geçişten önceki cumartesi planlanır; hatırlatıcı yerel 18:00'de kalır.
        let dates = ReminderSchedule.reminderDates(
            now: berlin.at("2026-03-28T12:00"), calendar: berlin.calendar, reminder: reminder(.saturday, .monday))

        #expect(dates.prefix(2) == [berlin.at("2026-03-28T18:00"), berlin.at("2026-03-30T18:00")])
        #expect(dates.prefix(2).map(berlin.offsetHours) == [1, 2])
    }

    @Test func windowCoversFourteenDaysFromToday() {
        let dates = ReminderSchedule.reminderDates(
            now: istanbul.at("2026-12-07T10:00"), calendar: istanbul.calendar, reminder: reminder(.monday, .sunday))

        #expect(ReminderSchedule.windowDays == 14)
        #expect(
            dates == [
                istanbul.at("2026-12-07T18:00"), istanbul.at("2026-12-13T18:00"), istanbul.at("2026-12-14T18:00"),
                istanbul.at("2026-12-20T18:00"),
            ])
    }

    @Test func everyDayAfterTodaysTimeGivesThirteenReminders() {
        let dates = ReminderSchedule.reminderDates(
            now: istanbul.at("2026-12-07T19:00"), calendar: istanbul.calendar,
            reminder: reminder(.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday))

        #expect(dates.count == 13)
        #expect(dates.first == istanbul.at("2026-12-08T18:00"))
        #expect(dates.last == istanbul.at("2026-12-20T18:00"))
    }

    @Test func skipTodayDropsOnlyTodaysReminder() {
        let dates = ReminderSchedule.reminderDates(
            now: istanbul.at("2026-12-07T10:00"), calendar: istanbul.calendar, reminder: reminder(.monday),
            skipToday: true)

        #expect(dates == [istanbul.at("2026-12-14T18:00")])
    }
}
