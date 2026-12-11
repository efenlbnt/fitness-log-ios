import Domain
import Foundation
import Testing
import UserNotifications

@testable import DataLayer

struct UserNotificationReminderSchedulerTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)
    private let center = FakeNotificationCenter()

    private func makeScheduler(status: UNAuthorizationStatus = .authorized) -> UserNotificationReminderScheduler {
        center.status.withLock { $0 = status }
        return UserNotificationReminderScheduler(center: center, clock: .fixed(now))
    }

    private var pending: [FakeNotificationCenter.Request] { center.pending.withLock { $0 } }

    @Test func eachDateBecomesAOneOffReminderInTheReminderCategory() async {
        let dates = [now.addingTimeInterval(3_600), now.addingTimeInterval(90_000)]

        await makeScheduler().replaceReminders(at: dates)

        #expect(
            pending.map(\.identifier) == [
                "workout-reminder-1970-01-12T14:46:40Z", "workout-reminder-1970-01-13T14:46:40Z",
            ])
        #expect(pending.map(\.interval) == [3_600, 90_000])
        #expect(pending.allSatisfy { $0.repeats == false })
        #expect(pending.allSatisfy { $0.categoryIdentifier == "workout-reminder" })
        #expect(pending.allSatisfy { $0.title != "reminder.notification.title" })
        #expect(pending.allSatisfy { $0.body != "reminder.notification.body" })
        #expect(center.categoryIdentifiers.withLock { $0 } == ["workout-reminder"])
    }

    @Test func replacingRemovesOnlyEarlierRemindersAndKeepsTheRestNotification() async {
        let scheduler = makeScheduler()
        UserNotificationRestScheduler(center: center, clock: .fixed(now)).schedule(at: now.addingTimeInterval(90))
        await scheduler.replaceReminders(at: [now.addingTimeInterval(3_600), now.addingTimeInterval(7_200)])

        await scheduler.replaceReminders(at: [now.addingTimeInterval(10_800)])

        #expect(pending.map(\.identifier).sorted() == ["rest-timer", "workout-reminder-1970-01-12T16:46:40Z"])
    }

    @Test func emptyDatesRemovesAllReminders() async {
        let scheduler = makeScheduler()
        await scheduler.replaceReminders(at: [now.addingTimeInterval(3_600)])

        await scheduler.replaceReminders(at: [])

        #expect(pending.isEmpty)
    }

    @Test func pastDatesAreNotScheduled() async {
        await makeScheduler().replaceReminders(at: [now, now.addingTimeInterval(-60)])

        #expect(pending.isEmpty)
    }

    @Test(arguments: [
        (UNAuthorizationStatus.notDetermined, NotificationAuthorizationStatus.notDetermined),
        (.denied, .denied), (.authorized, .authorized), (.provisional, .authorized),
    ])
    func authorizationStatusIsMapped(status: UNAuthorizationStatus, expected: NotificationAuthorizationStatus) async {
        #expect(await makeScheduler(status: status).authorizationStatus() == expected)
    }

    @Test(arguments: [UNAuthorizationStatus.authorized, .denied])
    func requestAsksOnlyWhenNotDeterminedAndReturnsTheAnswer(answer: UNAuthorizationStatus) async {
        center.statusAfterRequest.withLock { $0 = answer }
        let scheduler = makeScheduler(status: .notDetermined)

        #expect(await scheduler.requestAuthorization() == (answer == .authorized))
        #expect(await scheduler.requestAuthorization() == (answer == .authorized))
        #expect(center.authorizationRequests.withLock { $0 } == 1)
    }

    @Test func failedRequestCountsAsDenied() async {
        center.authorizationFails.withLock { $0 = true }

        #expect(await makeScheduler(status: .notDetermined).requestAuthorization() == false)
    }

    @Test(arguments: [
        ("en", "Time to work out", "No workout logged today yet. Tap to start one."),
        ("tr", "Antrenman zamanı", "Bugün henüz antrenman kaydetmedin. Başlamak için dokun."),
    ])
    func notificationTextIsLocalized(language: String, title: String, body: String) throws {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))

        #expect(bundle.localizedString(forKey: "reminder.notification.title", value: nil, table: nil) == title)
        #expect(bundle.localizedString(forKey: "reminder.notification.body", value: nil, table: nil) == body)
    }

    @Test func onlyTheRestNotificationIsHiddenInTheForeground() {
        #expect(ForegroundNotificationSuppressor.presentationOptions(forIdentifier: "rest-timer").isEmpty)
        #expect(
            ForegroundNotificationSuppressor.presentationOptions(forIdentifier: "workout-reminder-x")
                == [.banner, .sound, .list])
    }
}
