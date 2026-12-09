import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// `ActiveWorkoutViewModel`: dinlenme sayacı, bitir/iptal diyalogları, bitir yarışları (`.noCompletedSets`,
/// `.notFound`) ve yazma hatası. Kurulum ve yardımcılar `ActiveWorkoutViewModelStateTests.swift`'te.
extension ActiveWorkoutViewModelStateTests {
    // MARK: - Dinlenme sayacı

    @Test(arguments: [(Int?.none, Int?.some(90)), (120, 120), (0, nil)])
    func completingStartsRestTimerWithTheExercisesRestTime(restSec: Int?, expectedSec: Int?) async throws {
        let benchId = try await addBenchPress()
        let workoutId = try await StartWorkout(repository: workouts, clock: clock)()
        let workoutExerciseId = try await workouts.addExercise(
            workoutId: workoutId, exerciseId: benchId, targetReps: nil, restSec: restSec)
        let setId = try await workouts.addSet(workoutExerciseId: workoutExerciseId, set: WorkoutSet(position: 0))
        let viewModel = makeViewModel()
        let observation = Task { await viewModel.observeActiveWorkout() }
        defer { observation.cancel() }
        try await eventually { firstSet(viewModel) != nil }
        restTimer.start(durationSec: 30)  // önceki setten kalan sayaç

        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "60"))
        viewModel.onEvent(.setTextChanged(setId: setId, field: .reps, text: "5"))
        viewModel.onEvent(.completeTapped(setId: setId))

        let expected = expectedSec.map {
            RestTimerState(endsAt: now.addingTimeInterval(TimeInterval($0)), totalSec: $0)
        }
        #expect(restTimer.state == expected)
    }

    // MARK: - Bitir / iptal

    @Test func discardAsksFirstThenDeletesTheWorkoutAndStopsTheTimer() async throws {
        let viewModel = makeViewModel()
        let observation = try await activeSession(viewModel, picking: [addBenchPress()])
        defer { observation.cancel() }
        try completeFirstSet(viewModel)
        let workoutId = try #require(active(viewModel)?.workoutId)
        #expect(restTimer.state != nil)

        viewModel.onEvent(.discardTapped)
        #expect(viewModel.uiState.dialog == .confirmDiscard)
        viewModel.onEvent(.dialogDismissed)
        #expect(viewModel.uiState.dialog == nil)
        #expect(restTimer.state != nil)

        viewModel.onEvent(.discardTapped)
        viewModel.onEvent(.discardConfirmed)
        #expect(viewModel.uiState.dialog == nil)
        await viewModel.lastWrite?.value

        #expect(try await firstValue(workouts.observeWorkout(id: workoutId)) == .some(nil))
        try await eventually { viewModel.uiState.content == .noActiveWorkout }
        #expect(restTimer.state == nil)
        #expect(viewModel.uiState.message == nil)
    }

    @Test func dismissingTheFinishConfirmationKeepsTheWorkout() async throws {
        let viewModel = makeViewModel()
        let observation = try await activeSession(viewModel, picking: [addBenchPress()])
        defer { observation.cancel() }
        try completeFirstSet(viewModel)

        viewModel.onEvent(.finishTapped)
        #expect(viewModel.uiState.dialog == .confirmFinish(incompleteSetCount: 0))
        viewModel.onEvent(.dialogDismissed)
        await viewModel.lastWrite?.value

        #expect(viewModel.uiState.dialog == nil)
        #expect(try await storedWorkout() != nil)
    }

    @Test func finishThatFindsNoCompletedSetsOffersDiscardInstead() async throws {
        // Onaydan sonra, bitirme yazılmadan hemen önce setler tamamlanmamış hale gelir.
        let repository = StubWorkoutRepository(base: workouts) { base, workoutId in
            let workout = try await currentValue(base.observeWorkout(id: workoutId))
            for var set in workout?.exercises.flatMap(\.sets) ?? [] {
                set.completed = false
                try await base.updateSet(set)
            }
        }
        let viewModel = makeViewModel(repository: repository)
        let observation = try await activeSession(viewModel, picking: [addBenchPress()])
        defer { observation.cancel() }
        try completeFirstSet(viewModel)

        viewModel.onEvent(.finishTapped)
        viewModel.onEvent(.finishConfirmed)
        await viewModel.lastWrite?.value

        #expect(viewModel.uiState.dialog == .noCompletedSets)
        #expect(viewModel.uiState.message == nil)
        #expect(try await storedWorkout() != nil)
    }

    @Test func finishRacingADiscardShowsNothingAndDoesNotCrash() async throws {
        // Antrenman, bitirme yazılmadan hemen önce (ör. başka yerden) iptal edilir → `.notFound`.
        let repository = StubWorkoutRepository(base: workouts) { base, workoutId in
            try await base.deleteWorkout(id: workoutId)
        }
        let viewModel = makeViewModel(repository: repository)
        let observation = try await activeSession(viewModel, picking: [addBenchPress()])
        defer { observation.cancel() }
        try completeFirstSet(viewModel)

        viewModel.onEvent(.finishTapped)
        viewModel.onEvent(.finishConfirmed)
        await viewModel.lastWrite?.value

        #expect(viewModel.uiState.dialog == nil)
        #expect(viewModel.uiState.message == nil)
        try await eventually { viewModel.uiState.content == .noActiveWorkout }
    }

    // MARK: - Yazma hatası

    @Test func failedWriteShowsGenericErrorUntilShownAndLaterWritesStillRun() async throws {
        let repository = StubWorkoutRepository(base: workouts)
        let viewModel = makeViewModel(repository: repository)
        let observation = try await activeSession(viewModel, picking: [addBenchPress()])
        defer { observation.cancel() }
        let setId = try #require(firstSet(viewModel)?.id)

        repository.setFailsWrites(true)
        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "60"))
        await viewModel.lastWrite?.value

        let message = try #require(viewModel.uiState.message)
        #expect(message.kind == .genericError)
        #expect(try await storedSet(id: setId)?.weightKg == nil)
        viewModel.onEvent(.messageShown(id: message.id))
        #expect(viewModel.uiState.message == nil)

        repository.setFailsWrites(false)
        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "61"))
        await viewModel.lastWrite?.value

        #expect(try await storedSet(id: setId)?.weightKg == 61)
        #expect(viewModel.uiState.message == nil)
    }

    @Test func failedFinishKeepsTheWorkoutInProgressAndShowsGenericError() async throws {
        let repository = StubWorkoutRepository(base: workouts)
        let viewModel = makeViewModel(repository: repository)
        let observation = try await activeSession(viewModel, picking: [addBenchPress()])
        defer { observation.cancel() }
        try completeFirstSet(viewModel)
        await viewModel.lastWrite?.value

        repository.setFailsWrites(true)
        viewModel.onEvent(.finishTapped)
        viewModel.onEvent(.finishConfirmed)
        await viewModel.lastWrite?.value

        #expect(viewModel.uiState.message?.kind == .genericError)
        #expect(active(viewModel) != nil)
        #expect(try await storedWorkout() != nil)
    }
}
