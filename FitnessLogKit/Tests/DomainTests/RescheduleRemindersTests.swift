import Domain
import Foundation
import TestSupport
import Testing

/// Saat İstanbul'da 2026-12-07 pazartesi 10:00'da sabit.
struct RescheduleRemindersTests {
    private let zone = ReminderTestCalendar("Europe/Istanbul")
    private let workouts = FakeWorkoutRepository(store: InMemoryStore())
    private let scheduler = FakeReminderScheduler()
    private let settings = FakeSettingsRepository(
        initial: UserSettings(reminder: ReminderSettings(isEnabled: true, days: [.monday])))

    private func reschedule() async throws {
        try await RescheduleReminders(
            settingsRepository: settings, workoutRepository: workouts, scheduler: scheduler,
            clock: .fixed(zone.at("2026-12-07T10:00"))
        )(calendar: zone.calendar)
    }

    @Test func schedulesSelectedDaysInTheWindow() async throws {
        try await reschedule()

        #expect(scheduler.pending == [zone.at("2026-12-07T18:00"), zone.at("2026-12-14T18:00")])
    }

    @Test func workoutStartedTodaySkipsTodaysReminder() async throws {
        _ = try await workouts.createWorkout(startedAt: zone.at("2026-12-07T09:00"), name: nil)

        try await reschedule()

        #expect(scheduler.pending == [zone.at("2026-12-14T18:00")])
    }

    @Test func turningTheReminderOffRemovesPendingReminders() async throws {
        try await reschedule()
        settings.updateReminder { reminder in
            var reminder = reminder
            reminder.isEnabled = false
            return reminder
        }

        try await reschedule()

        #expect(scheduler.pending.isEmpty)
    }

    @Test(arguments: [NotificationAuthorizationStatus.notDetermined, .denied])
    func withoutPermissionNothingIsScheduledOrAsked(status: NotificationAuthorizationStatus) async throws {
        scheduler.authorization = status

        try await reschedule()

        #expect(scheduler.replaceCount == 0)
        #expect(scheduler.authorizationRequests == 0)
    }
}
