import Foundation
import Synchronization
import UserNotifications

@testable import DataLayer

/// Bekleyen istekleri kimliğe göre tutar; aynı kimlikle `add` gerçek merkez gibi yerine geçer.
final class FakeNotificationCenter: NotificationCenterClient {
    /// `UNNotificationRequest` `Sendable` olmadığından testin baktığı alanlar.
    struct Request: Sendable {
        let identifier: String
        let interval: TimeInterval?
        let repeats: Bool?
        let title: String
        let body: String
        let categoryIdentifier: String
    }

    let status = Mutex(UNAuthorizationStatus.notDetermined)
    /// Durum `.notDetermined` iken izin isteğinden sonraki durum (kullanıcının yanıtı).
    let statusAfterRequest = Mutex(UNAuthorizationStatus.authorized)
    let authorizationFails = Mutex(false)
    let authorizationRequests = Mutex(0)
    let pending = Mutex<[Request]>([])
    let removedDelivered = Mutex<[String]>([])
    let categoryIdentifiers = Mutex<Set<String>>([])

    private struct AuthorizationError: Error {}

    func authorizationStatus() async -> UNAuthorizationStatus {
        status.withLock { $0 }
    }

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        authorizationRequests.withLock { $0 += 1 }
        if authorizationFails.withLock({ $0 }) { throw AuthorizationError() }
        let granted = statusAfterRequest.withLock { $0 }
        status.withLock { $0 = granted }
        return granted == .authorized
    }

    func add(_ request: UNNotificationRequest) {
        let trigger = request.trigger as? UNTimeIntervalNotificationTrigger
        let recorded = Request(
            identifier: request.identifier, interval: trigger?.timeInterval, repeats: trigger?.repeats,
            title: request.content.title, body: request.content.body,
            categoryIdentifier: request.content.categoryIdentifier)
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

    func pendingNotificationIdentifiers() async -> [String] {
        pending.withLock { $0.map(\.identifier) }
    }

    func setNotificationCategories(_ categories: Set<UNNotificationCategory>) {
        categoryIdentifiers.withLock { $0 = Set(categories.map(\.identifier)) }
    }
}
