import Domain
import Foundation
import Synchronization
import TestSupport
import Testing

@testable import UI

/// Rutin editörü: egzersiz eklenirken kaydet/kapat, okuma hatası ve iptal edilen yükleme.
@MainActor
struct RoutineEditorViewModelLoadingTests {
    private let store = InMemoryStore()
    private let exercises: FakeExerciseRepository
    private let routines: FakeRoutineRepository

    init() {
        exercises = FakeExerciseRepository(store: store)
        routines = FakeRoutineRepository(store: store)
    }

    private func makeViewModel() -> RoutineEditorViewModel {
        RoutineEditorViewModel(
            routineId: nil, routineRepository: routines, exerciseRepository: exercises,
            locale: Locale(identifier: "en_US"))
    }

    private func savedRoutines() async throws -> [Routine] {
        try #require(try await firstValue(routines.observeRoutines()))
    }

    @Test func saveAndCloseWaitForPendingExerciseAdds() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let viewModel = makeViewModel()
        viewModel.name = "Push"

        viewModel.onEvent(.exercisesPicked([benchId]))
        #expect(viewModel.uiState.isAddingExercises)
        viewModel.onEvent(.saveTapped)
        viewModel.onEvent(.backTapped)
        #expect(viewModel.uiState.isSaving == false)
        #expect(viewModel.uiState.isClosed == false)
        #expect(viewModel.uiState.isDiscardDialogPresented == false)

        await viewModel.lastTask?.value
        #expect(viewModel.uiState.isAddingExercises == false)
        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        #expect(try await savedRoutines().first?.exercises.map(\.exercise.name) == ["Bench Press"])
        #expect(viewModel.uiState.isClosed)
    }

    @Test func readErrorShowsGenericErrorNotMissing() async throws {
        let viewModel = RoutineEditorViewModel(
            routineId: 1, routineRepository: StubRoutineRepository(base: routines, read: .fail),
            exerciseRepository: exercises)

        await viewModel.load()

        #expect(viewModel.uiState.loadFailed)
        #expect(viewModel.uiState.isMissing == false)
        #expect(viewModel.uiState.isLoading == false)
        viewModel.onEvent(.backTapped)
        #expect(viewModel.uiState.isClosed)
    }

    @Test func cancelledLoadIsRetriedOnTheNextCall() async throws {
        let routineId = try await routines.saveRoutine(Routine(name: "Push"))
        let stub = StubRoutineRepository(base: routines, read: .hangOnce)
        let viewModel = RoutineEditorViewModel(
            routineId: routineId, routineRepository: stub, exerciseRepository: exercises)

        let firstLoad = Task { await viewModel.load() }
        try await eventually { stub.readCount.withLock { $0 } == 1 }
        firstLoad.cancel()
        await firstLoad.value
        #expect(viewModel.uiState.isLoading)
        #expect(viewModel.uiState.isMissing == false)

        await viewModel.load()
        #expect(viewModel.name == "Push")
        #expect(viewModel.uiState.isLoading == false)
    }
}

/// Fake'e delege eden; `read` ile rutin okumasını başarısız kılan veya ilk okumada hiç değer vermeyen (iptal edilene
/// kadar bekleyen) `RoutineRepository`.
private final class StubRoutineRepository: RoutineRepository {
    enum Read {
        case fail
        case hangOnce
    }

    struct ReadError: Error {}

    let readCount = Mutex(0)
    private let pending = Mutex<[AsyncThrowingStream<Routine?, any Error>.Continuation]>([])
    private let base: FakeRoutineRepository
    private let read: Read

    init(base: FakeRoutineRepository, read: Read) {
        self.base = base
        self.read = read
    }

    func observeRoutines() -> any AsyncSequence<[Routine], any Error> & Sendable {
        base.observeRoutines()
    }

    func observeRoutine(id: Int64) -> any AsyncSequence<Routine?, any Error> & Sendable {
        let count = readCount.withLock {
            $0 += 1
            return $0
        }
        switch read {
        case .fail:
            return AsyncThrowingStream { $0.finish(throwing: ReadError()) }
        case .hangOnce where count == 1:
            // Devamı saklanır: bırakılırsa dizi hemen biterdi.
            let (stream, continuation) = AsyncThrowingStream<Routine?, any Error>.makeStream()
            pending.withLock { $0.append(continuation) }
            return stream
        case .hangOnce:
            return base.observeRoutine(id: id)
        }
    }

    func saveRoutine(_ routine: Routine) async throws -> Int64 {
        try await base.saveRoutine(routine)
    }

    func deleteRoutine(id: Int64) async throws {
        try await base.deleteRoutine(id: id)
    }
}
