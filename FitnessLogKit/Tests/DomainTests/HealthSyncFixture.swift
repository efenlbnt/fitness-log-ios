import Domain
import Foundation
import TestSupport
import Testing

/// Sağlık senkronu testlerinin ortak kurulumu: aynı `InMemoryStore`'u ve sabit saati paylaşan fake'ler. Antrenman
/// deposu bitirmede antrenmanı kuyruğa ekler; kuyrukta değilse version'ı `nowMillis` olur.
struct HealthSyncFixture {
    static let now = Date(timeIntervalSince1970: 1_700_000_000)
    static let nowMillis: Int64 = 1_700_000_000_000

    let store = InMemoryStore()
    let gateway = FakeHealthGateway()
    let workouts: FakeWorkoutRepository
    let healthSync: FakeHealthSyncRepository

    init() {
        workouts = FakeWorkoutRepository(store: store, clock: .fixed(Self.now))
        healthSync = FakeHealthSyncRepository(store: store, clock: .fixed(Self.now))
    }

    var syncHealth: SyncHealth {
        SyncHealth(healthSync: healthSync, gateway: gateway, workoutRepository: workouts)
    }

    func finishedWorkout() async throws -> Int64 {
        let id = try await workouts.createWorkout(startedAt: Self.now.addingTimeInterval(-3_600), name: nil)
        try await workouts.finishWorkout(id: id, finishedAt: Self.now)
        return id
    }

    /// `workoutId`'nin kuyruktaki girişi.
    func queuedEntry(_ workoutId: Int64) throws -> PendingHealthSync {
        try #require(healthSync.queued.first { $0.workoutId == workoutId })
    }

    /// Kuyruktaki her girişi senkronlanmış gibi çıkarır (`SyncHealth`'in başarıda yaptığı gibi).
    func markAllSynced() async throws {
        for entry in healthSync.queued {
            try await healthSync.deleteIfVersion(workoutId: entry.workoutId, version: entry.version)
        }
    }

    func activeWorkout() async throws -> Int64 {
        try await workouts.createWorkout(startedAt: Self.now, name: nil)
    }
}
