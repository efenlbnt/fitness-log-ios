import Domain
import Foundation

/// Bildirim planlamayan, kayıt da tutmayan `RestNotificationScheduler`; planlamanın doğrulanmadığı testler için.
public struct NoopRestNotificationScheduler: RestNotificationScheduler {
    public init() {}

    public func requestAuthorizationIfNeeded() async {}
    public func schedule(at date: Date) {}
    public func cancel() {}
}
