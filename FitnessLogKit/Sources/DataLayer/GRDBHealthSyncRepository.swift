import Domain
import Foundation
import GRDB
import Synchronization

/// `HealthSyncRepository`'nin implementasyonu: anahtar `UserDefaults`'ta (spec §10: ayarlardan ayrı depo), kuyruk
/// GRDB'de. Sözleşme protokolün doc-comment'indedir.
///
/// Anahtar gözlemi: anahtar yalnızca bu repository üzerinden yazılır, bu yüzden `setEnabled` değişikliği
/// abonelere kendisi yayar (`UserDefaults.didChangeNotification` her anahtarın değişiminde gelir ve `Notification`
/// `Sendable` değildir; KVO jetonu da `Sendable` değildir). Bu yüzden uygulamada **tek örnek** paylaşılmalıdır;
/// başka örneğin veya sürecin yazması gözlemlenmez.
public final class GRDBHealthSyncRepository: HealthSyncRepository {
    static let enabledKey = "healthSyncEnabled"

    private struct Subscribers {
        var nextId = 0
        var continuations: [Int: AsyncThrowingStream<Bool, any Error>.Continuation] = [:]
    }

    private let writer: any DatabaseWriter
    /// `UserDefaults` `Sendable` işaretli değil ama Apple'a göre iş parçacığı güvenli; burada ayrıca her erişim
    /// `subscribers` kilidi altında.
    nonisolated(unsafe) private let defaults: UserDefaults
    private let clock: AppClock
    /// Anahtarın okunması/yazılması ve abonelere yayın bu kilit altında: yeni abone, kaçırdığı bir değişiklik
    /// olmadan güncel değeri alır ve yayın sırası yazma sırasıdır.
    private let subscribers = Mutex(Subscribers())

    public init(writer: any DatabaseWriter, defaults: UserDefaults, clock: AppClock) {
        self.writer = writer
        self.defaults = defaults
        self.clock = clock
    }

    public func observeIsEnabled() -> any AsyncSequence<Bool, any Error> & Sendable {
        let (stream, continuation) = AsyncThrowingStream<Bool, any Error>.makeStream()
        let id = subscribers.withLock { state in
            continuation.yield(defaults.bool(forKey: Self.enabledKey))
            let id = state.nextId
            state.nextId += 1
            state.continuations[id] = continuation
            return id
        }
        // Abone ayrı görevde kaldırılır: `setEnabled` kilidi tutarken `yield` ediyor; sonlanma işleyicisinde kilidi
        // senkron almak kilitleri ters sırada alıp kilitlenebilir (bkz. `InMemoryStore.observe`).
        continuation.onTermination = { [weak self] _ in
            Task { self?.subscribers.withLock { _ = $0.continuations.removeValue(forKey: id) } }
        }
        return stream
    }

    public func setEnabled(_ enabled: Bool) async throws {
        subscribers.withLock { state in
            guard defaults.bool(forKey: Self.enabledKey) != enabled else { return }
            defaults.set(enabled, forKey: Self.enabledKey)
            for continuation in state.continuations.values {
                continuation.yield(enabled)
            }
        }
    }

    public func pendingEntries() async throws -> [PendingHealthSync] {
        try await writer.read(Self.fetchPending)
    }

    public func observePending() -> any AsyncSequence<[PendingHealthSync], any Error> & Sendable {
        ValueObservation
            .tracking(Self.fetchPending)
            .removeDuplicates()
            .values(in: writer)
    }

    public func enqueueAllFinished() async throws {
        let now = clock.now()
        try await writer.write { db in
            try HealthSyncQueue.enqueueAllFinished(db, now: now)
        }
    }

    public func deleteIfVersion(workoutId: Int64, version: Int64) async throws {
        try await writer.write { db in
            try db.execute(
                sql: "DELETE FROM health_sync_queue WHERE workout_id = ? AND version = ?",
                arguments: [workoutId, version]
            )
        }
    }

    private static func fetchPending(_ db: Database) throws -> [PendingHealthSync] {
        try HealthSyncQueueRecord
            .order(Column("version"), Column("workout_id"))
            .fetchAll(db)
            .map { $0.toDomain() }
    }
}
