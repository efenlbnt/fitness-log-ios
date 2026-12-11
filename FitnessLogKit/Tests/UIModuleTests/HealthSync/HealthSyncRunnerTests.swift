import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Çalıştırıcı, gerçek `SyncHealth` ve fake'lerle. Senkron açık ve izinliyken her çalıştırma kuyruğu bir kez
/// okur; `runs` bunları sayar. Bitirme antrenmanı kuyruğa ekler (yeni bir kuyruk girişi, tetik); saat sabit
/// olduğundan her yeni girişin version'ı `version`.
@MainActor
struct HealthSyncRunnerTests {
    private let store = InMemoryStore()
    private let gateway = FakeHealthGateway()
    private let workouts: FakeWorkoutRepository
    private let healthSync: FakeHealthSyncRepository

    private let version: Int64 = 1_000_000

    init() {
        let clock = AppClock.fixed(Date(timeIntervalSince1970: 1_000))
        workouts = FakeWorkoutRepository(store: store, clock: clock)
        healthSync = FakeHealthSyncRepository(store: store, clock: clock)
    }

    private var runs: Int { healthSync.pendingReadCount }

    private var upserts: [FakeHealthGateway.Call] {
        gateway.calls.filter { if case .upsert = $0 { true } else { false } }
    }

    private func finishedWorkout() async throws -> Int64 {
        let id = try await workouts.createWorkout(startedAt: Date(timeIntervalSince1970: 0), name: nil)
        try await workouts.finishWorkout(id: id, finishedAt: Date(timeIntervalSince1970: 60))
        return id
    }

    private func startRunner() -> Task<Void, Never> {
        let syncHealth = SyncHealth(healthSync: healthSync, gateway: gateway, workoutRepository: workouts)
        let runner = HealthSyncRunner(healthSync: healthSync, syncHealth: syncHealth, readRetryDelay: .milliseconds(10))
        return Task { await runner.run() }
    }

    @Test func startedWithSyncOnRunsOnceAndMarkingEntriesSyncedDoesNotRunAgain() async throws {
        try await healthSync.setEnabled(true)
        let first = try await finishedWorkout()
        let runner = startRunner()
        defer { runner.cancel() }
        try await eventually { healthSync.queued.isEmpty }

        // Senkronlanan girişin silinmesi tetikleseydi burada fazladan bir çalıştırma olurdu.
        let second = try await finishedWorkout()
        try await eventually { healthSync.queued.isEmpty }

        #expect(
            upserts == [
                .upsert(workoutId: first, version: version),
                .upsert(workoutId: second, version: version),
            ]
        )
        #expect(runs == 2)
    }

    @Test func syncOffDoesNotWriteEvenNewEntriesUntilTurnedOn() async throws {
        let first = try await finishedWorkout()
        let runner = startRunner()
        defer { runner.cancel() }
        let second = try await finishedWorkout()

        try await healthSync.setEnabled(true)
        try await eventually { healthSync.queued.isEmpty }

        #expect(
            upserts == [
                .upsert(workoutId: first, version: version),
                .upsert(workoutId: second, version: version),
            ]
        )
        #expect(runs == 1)
    }

    @Test func failedEntryIsRetriedOnTheNextTrigger() async throws {
        try await healthSync.setEnabled(true)
        let failingId = try await finishedWorkout()
        let failing = PendingHealthSync(workoutId: failingId, version: version)
        gateway.writeFailures = [failingId: TestError()]
        let runner = startRunner()
        defer { runner.cancel() }
        try await eventually { upserts.count == 1 }
        #expect(healthSync.queued == [failing])

        gateway.writeFailures = [:]
        let next = try await finishedWorkout()
        try await eventually { healthSync.queued.isEmpty }

        #expect(
            upserts == [
                .upsert(workoutId: failingId, version: version),
                .upsert(workoutId: failingId, version: version),
                .upsert(workoutId: next, version: version),
            ]
        )
    }

    @Test func failingRunDoesNotStopTheRunner() async throws {
        try await healthSync.setEnabled(true)
        let first = try await finishedWorkout()
        healthSync.nextPendingReadFailure = TestError()
        let runner = startRunner()
        defer { runner.cancel() }
        try await eventually { runs == 1 }
        #expect(healthSync.queued == [PendingHealthSync(workoutId: first, version: version)])

        _ = try await finishedWorkout()
        try await eventually { healthSync.queued.isEmpty }

        #expect(upserts.count == 2)
    }

    @Test func failingQueueObservationIsRetriedAndTheRunnerKeepsWorking() async throws {
        try await healthSync.setEnabled(true)
        let id = try await finishedWorkout()
        healthSync.nextObservePendingFailure = TestError()
        let runner = startRunner()
        defer { runner.cancel() }

        try await eventually { healthSync.queued.isEmpty }

        #expect(upserts == [.upsert(workoutId: id, version: version)])
    }

    @Test func cancellingTheRunnerDuringAWriteStopsItAndKeepsTheEntryQueued() async throws {
        try await healthSync.setEnabled(true)
        let id = try await finishedWorkout()
        gateway.suspendingWrites = [id]
        let runner = startRunner()
        try await eventually { !gateway.calls.isEmpty }

        runner.cancel()
        await runner.value

        #expect(healthSync.queued == [PendingHealthSync(workoutId: id, version: version)])
    }
}

private struct TestError: Error {}
