import Domain
import Foundation
import TestSupport
import Testing

struct SetHealthSyncEnabledTests {
    private let fixture = HealthSyncFixture()

    private func isEnabled() async throws -> Bool? {
        for try await enabled in fixture.healthSync.observeIsEnabled() {
            return enabled
        }
        return nil
    }

    @Test func enablingQueuesEveryFinishedWorkoutButNotTheActiveOne() async throws {
        let first = try await fixture.finishedWorkout()
        let second = try await fixture.finishedWorkout()
        _ = try await fixture.activeWorkout()
        // Bitirme kuyruğa eklemişti; daha önce senkronlanmış gibi kuyruk boş başlasın.
        try await fixture.markAllSynced()

        try await SetHealthSyncEnabled(healthSync: fixture.healthSync)(true)

        #expect(try await isEnabled() == true)
        #expect(
            fixture.healthSync.queued == [
                PendingHealthSync(workoutId: first, version: HealthSyncFixture.nowMillis),
                PendingHealthSync(workoutId: second, version: HealthSyncFixture.nowMillis),
            ]
        )
    }

    /// Ör. izin verildikten sonra yeniden açmak: tam yeniden senkron, kuyruktakiler yeni version alır.
    @Test func enablingAgainRequeuesWithHigherVersions() async throws {
        let id = try await fixture.finishedWorkout()
        let setEnabled = SetHealthSyncEnabled(healthSync: fixture.healthSync)
        try await setEnabled(true)
        let queued = try fixture.queuedEntry(id)

        try await setEnabled(true)

        #expect(fixture.healthSync.queued == [PendingHealthSync(workoutId: id, version: queued.version + 1)])
    }

    @Test func disablingKeepsTheQueueAndQueuesNothing() async throws {
        let setEnabled = SetHealthSyncEnabled(healthSync: fixture.healthSync)
        let id = try await fixture.finishedWorkout()
        try await setEnabled(true)
        let queued = fixture.healthSync.queued
        #expect(queued.map(\.workoutId) == [id])

        try await setEnabled(false)

        #expect(try await isEnabled() == false)
        // Aynı version'lar: kapatmak kuyruktan çıkarmadı ve yeniden eklemedi.
        #expect(fixture.healthSync.queued == queued)
    }
}
