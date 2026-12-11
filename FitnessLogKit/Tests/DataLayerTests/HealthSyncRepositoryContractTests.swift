import DataLayer
import Domain
import Foundation
import TestSupport
import Testing

/// `HealthSyncRepository` sözleşmesi; fake ve GRDB implementasyonu aynı testlerden geçer. GRDB'de anahtar her test
/// için geçici bir `UserDefaults` suite'inde; suite test bitince silinir. Saat `TestDates.late`'te sabit.
final class HealthSyncRepositoryContractTests {
    private let nowMillis: Int64 = 1_700_007_200_000
    private let clock = AppClock.fixed(TestDates.late)
    private let suiteName = "HealthSyncRepositoryContractTests-\(UUID().uuidString)"

    deinit {
        UserDefaults().removePersistentDomain(forName: suiteName)
    }

    private func make(_ kind: RepositoryKind) throws
        -> (healthSync: any HealthSyncRepository, workouts: any WorkoutRepository)
    {
        switch kind {
        case .fake:
            let store = InMemoryStore()
            return (
                FakeHealthSyncRepository(store: store, clock: clock),
                FakeWorkoutRepository(store: store, clock: clock)
            )
        case .grdb:
            let writer = try makeEmptyGRDBDatabase()
            let defaults = try #require(UserDefaults(suiteName: suiteName))
            return (
                GRDBHealthSyncRepository(writer: writer, defaults: defaults, clock: clock),
                GRDBWorkoutRepository(writer: writer, clock: clock)
            )
        }
    }

    // MARK: - Anahtar

    @Test(arguments: RepositoryKind.allCases)
    func switchIsOffByDefaultAndEmitsOnlyChanges(kind: RepositoryKind) async throws {
        let (healthSync, _) = try make(kind)
        var values = observe(healthSync.observeIsEnabled()).makeAsyncIterator()
        #expect(try await values.next { _ in true } == false)

        try await healthSync.setEnabled(false)
        try await healthSync.setEnabled(true)
        try await healthSync.setEnabled(true)
        try await healthSync.setEnabled(false)

        #expect(try await values.next { _ in true } == true)
        #expect(try await values.next { _ in true } == false)
        #expect(try await currentValue(healthSync.observeIsEnabled()) == false)
    }

    @Test func grdbSwitchIsStoredInUserDefaults() async throws {
        let writer = try makeEmptyGRDBDatabase()
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        try await GRDBHealthSyncRepository(writer: writer, defaults: defaults, clock: clock).setEnabled(true)

        let reopened = GRDBHealthSyncRepository(writer: writer, defaults: defaults, clock: clock)

        #expect(try await currentValue(reopened.observeIsEnabled()) == true)
    }

    // MARK: - Kuyruk

    @Test(arguments: RepositoryKind.allCases)
    func enqueueAllFinishedQueuesFinishedWorkoutsOnlyAndRaisesExistingVersions(kind: RepositoryKind) async throws {
        let (healthSync, workouts) = try make(kind)
        let first = try await finishedWorkout(workouts)
        let second = try await finishedWorkout(workouts)
        try await healthSync.deleteIfVersion(workoutId: second, version: nowMillis)
        _ = try await workouts.createWorkout(startedAt: TestDates.late, name: nil)

        try await healthSync.enqueueAllFinished()

        // Sıra: version artan (ikincisi kuyruktan çıkmıştı, version = şimdi), sonra ilki (eski + 1).
        #expect(
            try await healthSync.pendingEntries() == [
                PendingHealthSync(workoutId: second, version: nowMillis),
                PendingHealthSync(workoutId: first, version: nowMillis + 1),
            ]
        )
    }

    @Test(arguments: RepositoryKind.allCases)
    func deleteIfVersionRemovesOnlyTheSameVersion(kind: RepositoryKind) async throws {
        let (healthSync, workouts) = try make(kind)
        let id = try await finishedWorkout(workouts)

        try await healthSync.deleteIfVersion(workoutId: id, version: nowMillis - 1)
        try await healthSync.deleteIfVersion(workoutId: 99, version: nowMillis)
        #expect(try await healthSync.pendingEntries() == [PendingHealthSync(workoutId: id, version: nowMillis)])

        try await healthSync.deleteIfVersion(workoutId: id, version: nowMillis)
        #expect(try await healthSync.pendingEntries() == [])
    }

    @Test(arguments: RepositoryKind.allCases)
    func observePendingEmitsCurrentThenChangesOldestFirst(kind: RepositoryKind) async throws {
        let (healthSync, workouts) = try make(kind)
        var values = observe(healthSync.observePending()).makeAsyncIterator()
        #expect(try await values.next { _ in true } == [])

        let first = try await finishedWorkout(workouts)
        let second = try await finishedWorkout(workouts)
        try await healthSync.enqueueAllFinished()

        // Sabit saatte eşit version'lar `workoutId` artan; sonra yeniden eklenen sona.
        #expect(
            try await values.next { $0.count == 2 && $0[0].version == nowMillis + 1 } == [
                PendingHealthSync(workoutId: first, version: nowMillis + 1),
                PendingHealthSync(workoutId: second, version: nowMillis + 1),
            ]
        )
        try await workouts.deleteWorkout(id: first)
        #expect(
            try await values.next { $0.last?.workoutId == first } == [
                PendingHealthSync(workoutId: second, version: nowMillis + 1),
                PendingHealthSync(workoutId: first, version: nowMillis + 2),
            ]
        )
    }

    private func finishedWorkout(_ workouts: any WorkoutRepository) async throws -> Int64 {
        let id = try await workouts.createWorkout(startedAt: TestDates.early, name: nil)
        try await workouts.finishWorkout(id: id, finishedAt: TestDates.middle)
        return id
    }
}
