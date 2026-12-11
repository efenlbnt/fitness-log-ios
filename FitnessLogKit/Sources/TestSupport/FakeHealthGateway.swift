import Domain
import Foundation
import Synchronization

/// Bellek içi `HealthGateway`; yazma, silme ve izin isteğini `calls`'a kaydeder.
public final class FakeHealthGateway: HealthGateway {
    public enum Call: Sendable, Hashable {
        case requestAuthorization
        case upsert(workoutId: Int64, version: Int64)
        case delete(workoutId: Int64)
    }

    private struct State {
        var isAvailable: Bool
        var authorization: HealthAuthorizationStatus
        var authorizationAfterRequest: HealthAuthorizationStatus = .authorized
        var calls: [Call] = []
        var writeFailures: [Int64: any Error] = [:]
        var suspendingWrites: Set<Int64> = []
    }

    private let state: Mutex<State>

    public init(isAvailable: Bool = true, authorization: HealthAuthorizationStatus = .authorized) {
        state = Mutex(State(isAvailable: isAvailable, authorization: authorization))
    }

    public var isAvailable: Bool {
        get { state.withLock { $0.isAvailable } }
        set { state.withLock { $0.isAvailable = newValue } }
    }

    /// `authorizationStatus()`'un döndürdüğü durum.
    public var authorization: HealthAuthorizationStatus {
        get { state.withLock { $0.authorization } }
        set { state.withLock { $0.authorization = newValue } }
    }

    /// Durum `.notDetermined` iken `requestAuthorization()` sonrası durum (kullanıcının yanıtı); varsayılanı
    /// `.authorized`.
    public var authorizationAfterRequest: HealthAuthorizationStatus {
        get { state.withLock { $0.authorizationAfterRequest } }
        set { state.withLock { $0.authorizationAfterRequest = newValue } }
    }

    public var calls: [Call] {
        state.withLock { $0.calls }
    }

    /// Antrenman id'sine yapılan her `upsert` / `delete` çağrısında fırlatılır.
    public var writeFailures: [Int64: any Error] {
        get { state.withLock { $0.writeFailures } }
        set { state.withLock { $0.writeFailures = newValue } }
    }

    /// Bu antrenman id'lerine `upsert` / `delete` iptal edilene kadar sürer (süren bir yazma), sonra
    /// `CancellationError` fırlatır.
    public var suspendingWrites: Set<Int64> {
        get { state.withLock { $0.suspendingWrites } }
        set { state.withLock { $0.suspendingWrites = newValue } }
    }

    public func authorizationStatus() -> HealthAuthorizationStatus {
        authorization
    }

    public func requestAuthorization() async {
        state.withLock { state in
            state.calls.append(.requestAuthorization)
            // Gerçeği gibi: yalnızca henüz sorulmadıysa sorar.
            if state.authorization == .notDetermined {
                state.authorization = state.authorizationAfterRequest
            }
        }
    }

    public func upsert(_ workout: Workout, version: Int64) async throws {
        try await write(.upsert(workoutId: workout.id, version: version), workoutId: workout.id)
    }

    public func delete(workoutId: Int64) async throws {
        try await write(.delete(workoutId: workoutId), workoutId: workoutId)
    }

    private func write(_ call: Call, workoutId: Int64) async throws {
        let (suspends, failure) = state.withLock { state in
            state.calls.append(call)
            return (state.suspendingWrites.contains(workoutId), state.writeFailures[workoutId])
        }
        if suspends {
            try await Task.sleep(for: .seconds(86_400))
        }
        if let failure { throw failure }
    }
}
