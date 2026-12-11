import Domain
import Foundation
import GRDB

/// `health_sync_queue` tablosuna yazmanın tek yeri; antrenman ve sağlık senkron repository'leri çağırdıkları
/// transaction'ın içinde kullanır (spec §9).
enum HealthSyncQueue {
    /// Antrenmanı kuyruğa ekler veya (kuyruktaysa) yeni version verir; version kuralı
    /// `PendingHealthSync.nextVersion`'dadır.
    static func enqueue(_ db: Database, workoutId: Int64, now: Date) throws {
        let current = try HealthSyncQueueRecord.fetchOne(db, key: workoutId)?.version
        let record = HealthSyncQueueRecord(
            workoutId: workoutId,
            version: PendingHealthSync.nextVersion(after: current, now: now)
        )
        try record.upsert(db)
    }

    /// Tüm bitmiş antrenmanları kuyruğa ekler (devam eden eklenmez).
    static func enqueueAllFinished(_ db: Database, now: Date) throws {
        let ids = try Int64.fetchAll(db, sql: "SELECT id FROM workout WHERE finished_at IS NOT NULL")
        for id in ids {
            try enqueue(db, workoutId: id, now: now)
        }
    }
}
