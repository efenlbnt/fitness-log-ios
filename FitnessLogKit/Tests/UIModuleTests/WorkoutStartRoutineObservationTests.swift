import Domain
import Foundation
import Synchronization
import TestSupport
import Testing

@testable import UI

/// Başlat ekranının rutin gözleminin yaşam döngüsü: görünümün `.task`'ı görünüm kaybolup yeniden görününce iptal
/// edilip yeniden başlatılır (BACKLOG: "Henüz rutin yok" gözlemi).
@MainActor
struct WorkoutStartRoutineObservationTests {
    private let store = InMemoryStore()
    private let routines: FakeRoutineRepository

    init() {
        routines = FakeRoutineRepository(store: store)
    }

    private func makeViewModel(routineRepository: any RoutineRepository) -> WorkoutStartViewModel {
        WorkoutStartViewModel(
            workoutRepository: FakeWorkoutRepository(store: store), routineRepository: routineRepository,
            clock: .fixed(Date(timeIntervalSince1970: 0)), notificationScheduler: NoopRestNotificationScheduler())
    }

    @Test func restartedObservationShowsRoutinesSavedWhileItWasStopped() async throws {
        let viewModel = makeViewModel(routineRepository: routines)
        let first = Task { await viewModel.observeRoutines() }
        try await eventually { viewModel.uiState.routines == [] }
        first.cancel()
        await first.value

        _ = try await routines.saveRoutine(Routine(name: "Push"))
        #expect(viewModel.uiState.routines == [])

        let second = Task { await viewModel.observeRoutines() }
        defer { second.cancel() }
        try await eventually { viewModel.uiState.routines?.map(\.name) == ["Push"] }
    }

    /// SwiftUI yeni `.task`'ı eskisi bitmeden başlatabilir: eski gözlemin iptali yeni listeyi ezmez.
    @Test func overlappingRestartEndsWithTheLatestRoutines() async throws {
        let viewModel = makeViewModel(routineRepository: routines)
        let first = Task { await viewModel.observeRoutines() }
        try await eventually { viewModel.uiState.routines == [] }

        let second = Task { await viewModel.observeRoutines() }
        defer { second.cancel() }
        _ = try await routines.saveRoutine(Routine(name: "Push"))
        first.cancel()
        await first.value
        try await eventually { viewModel.uiState.routines?.map(\.name) == ["Push"] }

        _ = try await routines.saveRoutine(Routine(name: "Legs"))
        try await eventually { viewModel.uiState.routines?.map(\.name) == ["Legs", "Push"] }
    }

    /// Okuma hatası gözlemi bitirir; liste son değerde (burada boş) kalır ve sonraki değişiklikleri görmez. Gözlem
    /// yeniden başlatılınca güncel liste gelir.
    @Test func failedObservationKeepsTheLastListUntilRestarted() async throws {
        let failingOnce = ScriptedRoutineRepository(base: routines, failsFirstObservation: true)
        let viewModel = makeViewModel(routineRepository: failingOnce)

        await viewModel.observeRoutines()
        #expect(viewModel.uiState.routines == [])
        _ = try await routines.saveRoutine(Routine(name: "Push"))
        #expect(viewModel.uiState.routines == [])

        let restarted = Task { await viewModel.observeRoutines() }
        defer { restarted.cancel() }
        try await eventually { viewModel.uiState.routines?.map(\.name) == ["Push"] }
    }

    @Test func failureBeforeTheFirstValueShowsAnEmptyList() async throws {
        let viewModel = makeViewModel(
            routineRepository: ScriptedRoutineRepository(base: routines, failsFirstObservation: true, firstValues: []))

        await viewModel.observeRoutines()

        #expect(viewModel.uiState.routines == [])
    }
}

/// Fake'e delege eden; ilk `observeRoutines()` aboneliği `firstValues`'u yayıp hata fırlatır (`failsFirstObservation`)
/// ve `setFailsWrites(true)` sonrası yazmalar hata fırlatır.
final class ScriptedRoutineRepository: RoutineRepository {
    struct ReadError: Error {}
    struct WriteError: Error {}

    private let base: any RoutineRepository
    private let firstValues: [[Routine]]
    private let pendingFailure: Mutex<Bool>
    private let failsWrites = Mutex(false)

    init(base: any RoutineRepository, failsFirstObservation: Bool = false, firstValues: [[Routine]] = [[]]) {
        self.base = base
        self.firstValues = firstValues
        pendingFailure = Mutex(failsFirstObservation)
    }

    func setFailsWrites(_ fails: Bool) {
        failsWrites.withLock { $0 = fails }
    }

    func observeRoutines() -> any AsyncSequence<[Routine], any Error> & Sendable {
        let fails = pendingFailure.withLock { pending in
            defer { pending = false }
            return pending
        }
        guard fails else { return base.observeRoutines() }
        return AsyncThrowingStream { [firstValues] continuation in
            for value in firstValues { continuation.yield(value) }
            continuation.finish(throwing: ReadError())
        }
    }

    func observeRoutine(id: Int64) -> any AsyncSequence<Routine?, any Error> & Sendable {
        base.observeRoutine(id: id)
    }

    func saveRoutine(_ routine: Routine) async throws -> Int64 {
        if failsWrites.withLock({ $0 }) { throw WriteError() }
        return try await base.saveRoutine(routine)
    }

    func deleteRoutine(id: Int64) async throws {
        if failsWrites.withLock({ $0 }) { throw WriteError() }
        try await base.deleteRoutine(id: id)
    }
}
