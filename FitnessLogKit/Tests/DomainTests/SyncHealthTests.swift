import Domain
import Foundation
import TestSupport
import Testing

struct SyncHealthTests {
    private let fixture = HealthSyncFixture()
    private var gateway: FakeHealthGateway { fixture.gateway }
    private var healthSync: FakeHealthSyncRepository { fixture.healthSync }
    private let deletedWorkoutId: Int64 = 99

    @Test func syncOffCallsNothing() async throws {
        let entry = try fixture.queuedEntry(try await fixture.finishedWorkout())

        try await fixture.syncHealth()

        #expect(gateway.calls.isEmpty)
        #expect(healthSync.queued == [entry])
    }

    @Test(arguments: [
        (true, HealthAuthorizationStatus.notDetermined),
        (true, .denied),
        (false, .authorized),
    ])
    func notAvailableOrNotAuthorizedWritesNothing(isAvailable: Bool, authorization: HealthAuthorizationStatus)
        async throws
    {
        try await healthSync.setEnabled(true)
        gateway.isAvailable = isAvailable
        gateway.authorization = authorization
        let entry = try fixture.queuedEntry(try await fixture.finishedWorkout())

        try await fixture.syncHealth()

        #expect(gateway.calls.isEmpty)
        #expect(healthSync.queued == [entry])
    }

    @Test func finishedWorkoutIsWrittenWithItsQueuedVersionAndRemovedFromTheQueue() async throws {
        try await healthSync.setEnabled(true)
        // Bitirme kuyruğa ekledi; yeniden ekleme version'ı büyütür, en sonuncusu yazılır.
        let id = try await fixture.finishedWorkout()
        let entry = try healthSync.enqueue(workoutId: id)

        let failures = try await fixture.syncHealth()

        #expect(failures.isEmpty)
        #expect(gateway.calls == [.upsert(workoutId: id, version: entry.version)])
        #expect(healthSync.queued.isEmpty)
    }

    @Test func deletedWorkoutHasItsRecordDeletedAndIsRemovedFromTheQueue() async throws {
        try await healthSync.setEnabled(true)
        try healthSync.enqueue(workoutId: deletedWorkoutId)

        try await fixture.syncHealth()

        #expect(gateway.calls == [.delete(workoutId: deletedWorkoutId)])
        #expect(healthSync.queued.isEmpty)
    }

    @Test func activeWorkoutIsNotWrittenAndStaysQueued() async throws {
        try await healthSync.setEnabled(true)
        let entry = try healthSync.enqueue(workoutId: try await fixture.activeWorkout())

        try await fixture.syncHealth()

        #expect(gateway.calls.isEmpty)
        #expect(healthSync.queued == [entry])
    }

    @Test func failedEntriesStayQueuedAndDoNotStopTheOthers() async throws {
        try await healthSync.setEnabled(true)
        let failingId = try await fixture.finishedWorkout()
        let otherId = try await fixture.finishedWorkout()
        let failing = try fixture.queuedEntry(failingId)
        let other = try fixture.queuedEntry(otherId)
        let deleted = try healthSync.enqueue(workoutId: deletedWorkoutId)
        gateway.writeFailures = [failingId: TestError(), deletedWorkoutId: TestError()]
        // Sabit saatte version'lar eşit: kuyruk sırası `workoutId` artan.

        let failures = try await fixture.syncHealth()

        #expect(
            gateway.calls == [
                .upsert(workoutId: failingId, version: failing.version),
                .upsert(workoutId: otherId, version: other.version),
                .delete(workoutId: deletedWorkoutId),
            ]
        )
        #expect(healthSync.queued == [failing, deleted])
        #expect(failures.map(\.entry) == [failing, deleted])
    }

    @Test func entryQueuedAgainDuringTheWriteStaysQueued() async throws {
        try await healthSync.setEnabled(true)
        let id = try await fixture.finishedWorkout()
        let synced = try fixture.queuedEntry(id)
        let gateway = ReenqueuingGateway(healthSync: healthSync)
        let syncHealth = SyncHealth(healthSync: healthSync, gateway: gateway, workoutRepository: fixture.workouts)

        try await syncHealth()

        #expect(healthSync.queued == [PendingHealthSync(workoutId: id, version: synced.version + 1)])
    }

    @Test func callersCancellationIsNotSwallowedAndKeepsTheEntriesQueued() async throws {
        try await healthSync.setEnabled(true)
        let cancelledId = try await fixture.finishedWorkout()
        let cancelled = try fixture.queuedEntry(cancelledId)
        let next = try fixture.queuedEntry(try await fixture.finishedWorkout())
        gateway.suspendingWrites = [cancelledId]
        let syncHealth = fixture.syncHealth
        let gateway = gateway
        let task = Task { try await syncHealth() }
        while gateway.calls.isEmpty { await Task.yield() }

        task.cancel()

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(gateway.calls == [.upsert(workoutId: cancelledId, version: cancelled.version)])
        #expect(healthSync.queued == [cancelled, next])
    }

    /// Ör. sağlık istemcisinin içindeki bir zaman aşımı; çağıran iptal edilmemiş.
    @Test func foreignCancellationErrorIsAFailedEntryAndTheOthersAreSynced() async throws {
        try await healthSync.setEnabled(true)
        let failingId = try await fixture.finishedWorkout()
        let failing = try fixture.queuedEntry(failingId)
        _ = try await fixture.finishedWorkout()
        gateway.writeFailures = [failingId: CancellationError()]

        let failures = try await fixture.syncHealth()

        #expect(healthSync.queued == [failing])
        #expect(failures.map(\.entry) == [failing])
    }
}

private struct TestError: Error {}

/// Yazma sırasında antrenmanı yeniden kuyruğa ekleyen gateway (ör. senkron sürerken düzenleme).
private struct ReenqueuingGateway: HealthGateway {
    let healthSync: FakeHealthSyncRepository
    let isAvailable = true

    func authorizationStatus() -> HealthAuthorizationStatus { .authorized }
    func requestAuthorization() async {}

    func upsert(_ workout: Workout, version: Int64) async throws {
        try healthSync.enqueue(workoutId: workout.id)
    }

    func delete(workoutId: Int64) async throws {}
}
