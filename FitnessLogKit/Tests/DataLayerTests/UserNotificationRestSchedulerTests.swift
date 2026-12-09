import Domain
import Foundation
import Synchronization
import Testing
import UserNotifications

@testable import DataLayer

struct UserNotificationRestSchedulerTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)
    private let center = FakeNotificationCenter()

    private func makeScheduler(status: UNAuthorizationStatus = .authorized) -> UserNotificationRestScheduler {
        center.status.withLock { $0 = status }
        return UserNotificationRestScheduler(center: center, clock: .fixed(now))
    }

    @Test func scheduleAddsRequestWithFixedIdentifierAndInterval() throws {
        makeScheduler().schedule(at: now.addingTimeInterval(90))

        let pending = center.pending.withLock { $0 }
        #expect(pending.count == 1)
        let request = try #require(pending.first)
        #expect(request.identifier == UserNotificationRestScheduler.identifier)
        #expect(request.interval == 90)
        #expect(request.repeats == false)
        #expect(request.title != "rest.notification.title")
        #expect(request.body != "rest.notification.body")
    }

    @Test(arguments: [
        ("en", "Rest is over", "Time for your next set."), ("tr", "Dinlenme bitti", "Sıradaki sete geçme zamanı."),
    ])
    func notificationTextIsLocalized(language: String, title: String, body: String) throws {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))

        #expect(bundle.localizedString(forKey: "rest.notification.title", value: nil, table: nil) == title)
        #expect(bundle.localizedString(forKey: "rest.notification.body", value: nil, table: nil) == body)
    }

    @Test func schedulingAgainReplacesThePendingRequest() throws {
        let scheduler = makeScheduler()
        scheduler.schedule(at: now.addingTimeInterval(90))
        scheduler.schedule(at: now.addingTimeInterval(105))

        let pending = center.pending.withLock { $0 }
        #expect(pending.count == 1)
        #expect(pending.first?.interval == 105)
    }

    @Test func cancelRemovesPendingAndDeliveredNotification() {
        let scheduler = makeScheduler()
        scheduler.schedule(at: now.addingTimeInterval(90))
        scheduler.cancel()

        #expect(center.pending.withLock { $0 }.isEmpty)
        #expect(center.removedDelivered.withLock { $0 } == [UserNotificationRestScheduler.identifier])
    }

    @Test(arguments: [0.0, -30.0, 0.4])
    func endInThePastOrNowFiresAfterAtLeastOneSecond(offset: TimeInterval) throws {
        makeScheduler().schedule(at: now.addingTimeInterval(offset))

        #expect(center.pending.withLock { $0 }.first?.interval == 1)
    }

    @Test func authorizationIsRequestedOnlyWhenNotDetermined() async {
        await makeScheduler(status: .notDetermined).requestAuthorizationIfNeeded()
        #expect(center.authorizationRequests.withLock { $0 } == 1)

        for status: UNAuthorizationStatus in [.denied, .authorized, .provisional] {
            await makeScheduler(status: status).requestAuthorizationIfNeeded()
        }
        #expect(center.authorizationRequests.withLock { $0 } == 1)
    }

    @Test func authorizationErrorIsSwallowed() async {
        center.authorizationFails.withLock { $0 = true }
        await makeScheduler(status: .notDetermined).requestAuthorizationIfNeeded()
        #expect(center.authorizationRequests.withLock { $0 } == 1)
    }
}

/// Bekleyen istekleri kimliğe göre tutar; aynı kimlikle `add` gerçek merkez gibi yerine geçer.
private final class FakeNotificationCenter: NotificationCenterClient {
    /// `UNNotificationRequest` `Sendable` olmadığından testin baktığı alanlar.
    struct Request: Sendable {
        let identifier: String
        let interval: TimeInterval?
        let repeats: Bool?
        let title: String
        let body: String
    }

    let status = Mutex(UNAuthorizationStatus.notDetermined)
    let authorizationFails = Mutex(false)
    let authorizationRequests = Mutex(0)
    let pending = Mutex<[Request]>([])
    let removedDelivered = Mutex<[String]>([])

    private struct AuthorizationError: Error {}

    func authorizationStatus() async -> UNAuthorizationStatus {
        status.withLock { $0 }
    }

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        authorizationRequests.withLock { $0 += 1 }
        if authorizationFails.withLock({ $0 }) { throw AuthorizationError() }
        return true
    }

    func add(_ request: UNNotificationRequest) {
        let trigger = request.trigger as? UNTimeIntervalNotificationTrigger
        let recorded = Request(
            identifier: request.identifier, interval: trigger?.timeInterval, repeats: trigger?.repeats,
            title: request.content.title, body: request.content.body)
        pending.withLock { requests in
            requests.removeAll { $0.identifier == recorded.identifier }
            requests.append(recorded)
        }
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        pending.withLock { requests in requests.removeAll { identifiers.contains($0.identifier) } }
    }

    func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {
        removedDelivered.withLock { $0 += identifiers }
    }
}
