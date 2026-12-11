import DataLayer
import Domain
import Foundation
import Synchronization
import TestSupport
import Testing

/// Sağlık senkronu uçtan uca (spec §9): gerçek GRDB antrenman deposu ve kuyruk + `SetHealthSyncEnabled` +
/// `SyncHealth` + fake gateway. Saat elle ilerletilir; her adım bir saniye sonra, ki yeniden kuyruğa girişler
/// gerçekteki gibi daha yüksek version alsın. Anahtar geçici bir `UserDefaults` suite'inde; test bitince silinir.
final class HealthSyncEndToEndTests {
    private let suiteName = "HealthSyncEndToEndTests-\(UUID().uuidString)"
    private let time = ManualTime(TestDates.late)
    private let gateway = FakeHealthGateway()
    private let workouts: GRDBWorkoutRepository
    private let healthSync: GRDBHealthSyncRepository

    init() throws {
        let writer = try makeEmptyGRDBDatabase()
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        workouts = GRDBWorkoutRepository(writer: writer, clock: time.clock)
        healthSync = GRDBHealthSyncRepository(writer: writer, defaults: defaults, clock: time.clock)
    }

    deinit {
        UserDefaults().removePersistentDomain(forName: suiteName)
    }

    private var syncHealth: SyncHealth {
        SyncHealth(healthSync: healthSync, gateway: gateway, workoutRepository: workouts)
    }

    private func setEnabled(_ enabled: Bool) async throws {
        try await SetHealthSyncEnabled(healthSync: healthSync)(enabled)
    }

    /// Saati bir saniye ilerletir ve yeni saatin milisaniyesini (o anki kuyruğa girişin version'ı) döndürür.
    @discardableResult
    private func tick() -> Int64 {
        time.advance(by: 1)
    }

    private func finishedWorkout() async throws -> Workout {
        let id = try await workouts.createWorkout(startedAt: TestDates.early, name: "Push")
        try await workouts.finishWorkout(id: id, finishedAt: TestDates.middle)
        return try #require(try await currentValue(workouts.observeWorkout(id: id)))
    }

    @Test func editDeleteAndUndoAreReflectedAndCancellingIsNot() async throws {
        try await setEnabled(true)
        let finishedVersion = tick()
        var workout = try await finishedWorkout()
        try await syncHealth()
        #expect(gateway.calls == [.upsert(workoutId: workout.id, version: finishedVersion)])

        let editedVersion = tick()
        workout.note = "Edited"
        try await workouts.saveEditedWorkout(workout)
        try await syncHealth()

        tick()
        try await workouts.deleteWorkout(id: workout.id)
        try await syncHealth()

        let restoredVersion = tick()
        try await workouts.restoreWorkout(workout)
        try await syncHealth()

        tick()
        let active = try await workouts.createWorkout(startedAt: TestDates.late, name: nil)
        try await workouts.deleteWorkout(id: active)
        try await syncHealth()

        #expect(
            gateway.calls == [
                .upsert(workoutId: workout.id, version: finishedVersion),
                .upsert(workoutId: workout.id, version: editedVersion),
                .delete(workoutId: workout.id),
                .upsert(workoutId: workout.id, version: restoredVersion),
            ]
        )
        #expect(try await healthSync.pendingEntries() == [])
    }

    @Test func changesMadeWhileSyncIsOffAreQueuedAndReflectedOnceItIsTurnedOn() async throws {
        let kept = try await finishedWorkout()
        let deleted = try await finishedWorkout()
        tick()
        try await workouts.deleteWorkout(id: deleted.id)
        _ = try await workouts.createWorkout(startedAt: TestDates.late, name: nil)
        try await syncHealth()
        #expect(gateway.calls.isEmpty)
        #expect(try await healthSync.pendingEntries().map(\.workoutId) == [kept.id, deleted.id])

        let enabledVersion = tick()
        try await setEnabled(true)
        try await syncHealth()

        #expect(
            gateway.calls == [
                .delete(workoutId: deleted.id),
                .upsert(workoutId: kept.id, version: enabledVersion),
            ]
        )
        #expect(try await healthSync.pendingEntries() == [])
    }

    @Test func failedWriteStaysQueuedAndIsRetriedOnTheNextRun() async throws {
        try await setEnabled(true)
        let version = tick()
        let failing = try await finishedWorkout()
        let other = try await finishedWorkout()
        gateway.writeFailures = [failing.id: TestError()]

        let failures = try await syncHealth()

        #expect(failures.map(\.entry) == [PendingHealthSync(workoutId: failing.id, version: version)])
        #expect(try await healthSync.pendingEntries() == [PendingHealthSync(workoutId: failing.id, version: version)])

        gateway.writeFailures = [:]
        #expect(try await syncHealth().isEmpty)

        #expect(
            gateway.calls == [
                .upsert(workoutId: failing.id, version: version),
                .upsert(workoutId: other.id, version: version),
                .upsert(workoutId: failing.id, version: version),
            ]
        )
        #expect(try await healthSync.pendingEntries() == [])
    }

    @Test func workoutEditedDuringItsWriteStaysQueuedWithTheNewVersionAndIsWrittenNext() async throws {
        try await setEnabled(true)
        let version = tick()
        var workout = try await finishedWorkout()
        workout.note = "Edited while syncing"
        let editedVersion = time.millis + 1_000
        let editingGateway = EditingGateway(gateway: gateway) { [workouts, time, workout] in
            time.advance(by: 1)
            try await workouts.saveEditedWorkout(workout)
        }

        try await SyncHealth(healthSync: healthSync, gateway: editingGateway, workoutRepository: workouts)()

        #expect(
            try await healthSync.pendingEntries() == [PendingHealthSync(workoutId: workout.id, version: editedVersion)])

        try await syncHealth()

        #expect(
            gateway.calls == [
                .upsert(workoutId: workout.id, version: version),
                .upsert(workoutId: workout.id, version: editedVersion),
            ]
        )
        #expect(try await healthSync.pendingEntries() == [])
    }
}

private struct TestError: Error {}

/// Elle ilerletilen saat.
private final class ManualTime: Sendable {
    private let date: Mutex<Date>

    init(_ date: Date) {
        self.date = Mutex(date)
    }

    var clock: AppClock {
        AppClock { [self] in date.withLock { $0 } }
    }

    var millis: Int64 {
        date.withLock { Int64(($0.timeIntervalSince1970 * 1000).rounded()) }
    }

    /// Saati `seconds` ilerletir; yeni saatin milisaniyesini döndürür.
    @discardableResult
    func advance(by seconds: TimeInterval) -> Int64 {
        date.withLock { $0.addTimeInterval(seconds) }
        return millis
    }
}

/// Yazmayı `gateway`'e iletmeden önce `edit`'i çalıştıran gateway (ör. senkron sürerken düzenleme).
private struct EditingGateway: HealthGateway {
    let gateway: FakeHealthGateway
    let edit: @Sendable () async throws -> Void

    var isAvailable: Bool { gateway.isAvailable }
    func authorizationStatus() -> HealthAuthorizationStatus { gateway.authorizationStatus() }
    func requestAuthorization() async { await gateway.requestAuthorization() }

    func upsert(_ workout: Workout, version: Int64) async throws {
        try await edit()
        try await gateway.upsert(workout, version: version)
    }

    func delete(workoutId: Int64) async throws {
        try await gateway.delete(workoutId: workoutId)
    }
}
