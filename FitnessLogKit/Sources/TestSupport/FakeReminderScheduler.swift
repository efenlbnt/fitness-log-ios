import Domain
import Foundation
import Synchronization

/// Bellek içi `ReminderScheduler`; bekleyen hatırlatıcıları ve `replaceReminders` çağrılarını tutar.
public final class FakeReminderScheduler: ReminderScheduler {
    private struct State {
        var authorization: NotificationAuthorizationStatus
        var authorizationAfterRequest: NotificationAuthorizationStatus = .authorized
        var authorizationRequests = 0
        var pending: [Date] = []
        var replaceCount = 0
    }

    private let state: Mutex<State>

    public init(authorization: NotificationAuthorizationStatus = .authorized) {
        state = Mutex(State(authorization: authorization))
    }

    /// `authorizationStatus()`'un döndürdüğü durum.
    public var authorization: NotificationAuthorizationStatus {
        get { state.withLock { $0.authorization } }
        set { state.withLock { $0.authorization = newValue } }
    }

    /// Durum `.notDetermined` iken `requestAuthorization()` sonrası durum (kullanıcının yanıtı); varsayılanı
    /// `.authorized`.
    public var authorizationAfterRequest: NotificationAuthorizationStatus {
        get { state.withLock { $0.authorizationAfterRequest } }
        set { state.withLock { $0.authorizationAfterRequest = newValue } }
    }

    /// Kullanıcıya izin sorulan (durum `.notDetermined` iken yapılan) istek sayısı.
    public var authorizationRequests: Int {
        state.withLock { $0.authorizationRequests }
    }

    /// Bekleyen hatırlatıcılar; başta boş.
    public var pending: [Date] {
        get { state.withLock { $0.pending } }
        set { state.withLock { $0.pending = newValue } }
    }

    /// `replaceReminders` çağrı sayısı.
    public var replaceCount: Int {
        state.withLock { $0.replaceCount }
    }

    public func authorizationStatus() async -> NotificationAuthorizationStatus {
        authorization
    }

    public func requestAuthorization() async -> Bool {
        state.withLock { state in
            if state.authorization == .notDetermined {
                state.authorizationRequests += 1
                state.authorization = state.authorizationAfterRequest
            }
            return state.authorization == .authorized
        }
    }

    public func replaceReminders(at dates: [Date]) async {
        state.withLock { state in
            state.pending = dates
            state.replaceCount += 1
        }
    }
}
