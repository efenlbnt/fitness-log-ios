import Domain
import Foundation
import Synchronization

/// `HealthSyncRepository`'nin bellek içi fake'i; sözleşme protokolün doc-comment'indedir.
///
/// Kuyruk paylaşılan `InMemoryStore`'dadır (`FakeWorkoutRepository` ile aynı örneği almalıdır): `enqueueAllFinished`
/// bitmiş antrenmanları oradan okur, `FakeWorkoutRepository` de bitir / düzenle / sil / geri yükle yollarında
/// antrenmanı oraya ekler. İkisine aynı saat verilirse version'lar tutarlıdır. Kuyruğa doğrudan bir giriş gereken
/// testler (ör. hiç var olmamış bir antrenman) `enqueue(workoutId:)` çağırır.
public final class FakeHealthSyncRepository: HealthSyncRepository {
    private struct TestState {
        var pendingReadCount = 0
        var nextPendingReadFailure: (any Error)?
        var nextObservePendingFailure: (any Error)?
    }

    private let store: InMemoryStore
    private let clock: AppClock
    private let testState = Mutex(TestState())

    public init(store: InMemoryStore, clock: AppClock) {
        self.store = store
        self.clock = clock
    }

    /// Güncel kuyruk, en eski önce.
    public var queued: [PendingHealthSync] {
        store.read { Self.sorted($0.healthSyncQueue) }
    }

    /// `pendingEntries()` çağrı sayısı; `SyncHealth` her (senkron açık ve izinli) çalıştırmada bir kez okur.
    public var pendingReadCount: Int {
        testState.withLock { $0.pendingReadCount }
    }

    /// Bir sonraki `pendingEntries()` çağrısı bunu fırlatır, sonra temizlenir.
    public var nextPendingReadFailure: (any Error)? {
        get { testState.withLock { $0.nextPendingReadFailure } }
        set { testState.withLock { $0.nextPendingReadFailure = newValue } }
    }

    /// Bir sonraki `observePending()` aboneliği hemen bununla biter, sonra temizlenir.
    public var nextObservePendingFailure: (any Error)? {
        get { testState.withLock { $0.nextObservePendingFailure } }
        set { testState.withLock { $0.nextObservePendingFailure = newValue } }
    }

    /// Antrenmanı kuyruğa ekler veya (kuyruktaysa) yeni version verir; girişi döndürür.
    @discardableResult
    public func enqueue(workoutId: Int64) throws -> PendingHealthSync {
        let now = clock.now()
        return try store.write { tables in
            tables.enqueueHealthSync(workoutId: workoutId, now: now)
            // `enqueueHealthSync` girişi sona ekler.
            return tables.healthSyncQueue[tables.healthSyncQueue.count - 1]
        }
    }

    public func observeIsEnabled() -> any AsyncSequence<Bool, any Error> & Sendable {
        store.observe { $0.healthSyncEnabled }
    }

    public func setEnabled(_ enabled: Bool) async throws {
        try store.write { $0.healthSyncEnabled = enabled }
    }

    public func pendingEntries() async throws -> [PendingHealthSync] {
        let failure = testState.withLock { state in
            state.pendingReadCount += 1
            defer { state.nextPendingReadFailure = nil }
            return state.nextPendingReadFailure
        }
        if let failure { throw failure }
        return queued
    }

    public func observePending() -> any AsyncSequence<[PendingHealthSync], any Error> & Sendable {
        let failure = testState.withLock { state in
            defer { state.nextObservePendingFailure = nil }
            return state.nextObservePendingFailure
        }
        if let failure {
            return AsyncThrowingStream { $0.finish(throwing: failure) }
        }
        return store.observe { Self.sorted($0.healthSyncQueue) }
    }

    public func enqueueAllFinished() async throws {
        let now = clock.now()
        try store.write { tables in
            for workout in tables.workouts.rows where workout.finishedAt != nil {
                tables.enqueueHealthSync(workoutId: workout.id, now: now)
            }
        }
    }

    public func deleteIfVersion(workoutId: Int64, version: Int64) async throws {
        try store.write { tables in
            tables.healthSyncQueue.removeAll { $0.workoutId == workoutId && $0.version == version }
        }
    }

    private static func sorted(_ queue: [PendingHealthSync]) -> [PendingHealthSync] {
        queue.sorted { ($0.version, $0.workoutId) < ($1.version, $1.workoutId) }
    }
}
