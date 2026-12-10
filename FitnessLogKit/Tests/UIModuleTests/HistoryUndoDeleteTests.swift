import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Geçmiş'te sil → geri al: kopya aynı id'lerle geri yüklenir, yalnızca mesajı güncel ve ekran görünürken.
@MainActor
struct HistoryUndoDeleteTests {
    private let store = InMemoryStore()
    private let exercises: FakeExerciseRepository
    private let workouts: FakeWorkoutRepository
    private let stub: StubWorkoutRepository
    private let viewModel: HistoryViewModel

    init() {
        exercises = FakeExerciseRepository(store: store)
        workouts = FakeWorkoutRepository(store: store)
        stub = StubWorkoutRepository(base: workouts)
        viewModel = makeHistoryViewModel(repository: stub)
    }

    private func addWorkout(day: Int) async throws -> Int64 {
        let benchId = try await addLibraryExercise("Bench \(day)", to: exercises)
        return try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 12, day, hour: 18), exerciseId: benchId,
            sets: [completedSet(weightKg: 100, reps: 5), completedSet(weightKg: 90, reps: 8)], to: workouts)
    }

    private func stored(_ id: Int64) async throws -> Workout? {
        try await currentValue(workouts.observeWorkout(id: id))
    }

    /// Silme isteği gönderir ve silindi mesajını bekler; mesajın id'si.
    private func delete(_ id: Int64) async throws -> Int {
        viewModel.onEvent(.deleteRequested(workoutId: id))
        await viewModel.lastWrite?.value
        let message = try #require(viewModel.uiState.message)
        #expect(message.kind == .workoutDeleted)
        return message.id
    }

    @Test func deleteIsImmediateAndUndoRestoresTheSameIds() async throws {
        let id = try await addWorkout(day: 3)
        let original = try #require(try await stored(id))

        let messageId = try await delete(id)
        #expect(try await stored(id) == nil)

        viewModel.onEvent(.undoTapped(messageId: messageId))
        #expect(viewModel.uiState.message == nil)
        await viewModel.lastWrite?.value

        #expect(try await stored(id) == original)
    }

    @Test func leavingTheScreenMakesTheDeleteFinal() async throws {
        let id = try await addWorkout(day: 3)
        let messageId = try await delete(id)

        viewModel.onEvent(.screenHidden)
        #expect(viewModel.uiState.message == nil)
        viewModel.onEvent(.undoTapped(messageId: messageId))
        await viewModel.lastWrite?.value

        #expect(try await stored(id) == nil)
    }

    @Test func aDeleteFinishingAfterTheScreenWasHiddenOffersNoUndo() async throws {
        let id = try await addWorkout(day: 3)
        let (gate, release) = AsyncStream<Void>.makeStream()
        let gated = StubWorkoutRepository(
            base: workouts,
            beforeDelete: {
                for await _ in gate { break }
            })
        let viewModel = makeHistoryViewModel(repository: gated)

        viewModel.onEvent(.deleteRequested(workoutId: id))
        viewModel.onEvent(.screenHidden)
        release.yield()
        await viewModel.lastWrite?.value

        #expect(viewModel.uiState.message == nil)
        #expect(try await stored(id) == nil)
    }

    @Test func dismissingTheMessageMakesTheDeleteFinal() async throws {
        let id = try await addWorkout(day: 3)
        let messageId = try await delete(id)

        viewModel.onEvent(.messageDismissed(id: messageId))
        viewModel.onEvent(.undoTapped(messageId: messageId))
        await viewModel.lastWrite?.value

        #expect(viewModel.uiState.message == nil)
        #expect(try await stored(id) == nil)
    }

    @Test func anOlderMessagesEventsDoNotAffectTheCurrentOne() async throws {
        let first = try await addWorkout(day: 3)
        let second = try await addWorkout(day: 4)
        let firstMessage = try await delete(first)
        let secondMessage = try await delete(second)

        viewModel.onEvent(.messageDismissed(id: firstMessage))
        viewModel.onEvent(.undoTapped(messageId: firstMessage))
        await viewModel.lastWrite?.value
        #expect(viewModel.uiState.message?.id == secondMessage)
        #expect(try await stored(first) == nil)

        // Yalnızca son silme geri alınabilir.
        viewModel.onEvent(.undoTapped(messageId: secondMessage))
        await viewModel.lastWrite?.value
        #expect(try await stored(first) == nil)
        #expect(try await stored(second) != nil)
    }

    @Test func aFailedDeleteShowsTheGenericErrorAndKeepsTheWorkout() async throws {
        let id = try await addWorkout(day: 3)
        stub.setFailsWrites(true)

        viewModel.onEvent(.deleteRequested(workoutId: id))
        await viewModel.lastWrite?.value

        #expect(viewModel.uiState.message?.kind == .genericError)
        #expect(try await stored(id) != nil)
    }

    @Test func aFailedUndoShowsItsOwnMessage() async throws {
        let id = try await addWorkout(day: 3)
        let messageId = try await delete(id)
        stub.setFailsWrites(true)

        viewModel.onEvent(.undoTapped(messageId: messageId))
        await viewModel.lastWrite?.value

        #expect(viewModel.uiState.message?.kind == .restoreFailed)
        #expect(try await stored(id) == nil)
    }

    @Test func deletingAnAlreadyDeletedWorkoutShowsNothing() async throws {
        viewModel.onEvent(.deleteRequested(workoutId: 42))
        await viewModel.lastWrite?.value

        #expect(viewModel.uiState.message == nil)
    }
}
