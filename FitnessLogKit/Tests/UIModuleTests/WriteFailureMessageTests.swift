import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Testi olmayan hata yolları: yazma veya okuma başarısız olunca ekran genel hatayı gösterir ve tutarlı kalır
/// (spec §11: yazma hatası mesajı).
@MainActor
struct WriteFailureMessageTests {
    private let store = InMemoryStore()
    private let exercises: FakeExerciseRepository
    private let workouts: FakeWorkoutRepository
    private let stub: StubWorkoutRepository
    private let routines: ScriptedRoutineRepository
    private let clock = AppClock.fixed(Date(timeIntervalSince1970: 1_000_000))

    init() {
        exercises = FakeExerciseRepository(store: store)
        workouts = FakeWorkoutRepository(store: store)
        stub = StubWorkoutRepository(base: workouts)
        routines = ScriptedRoutineRepository(base: FakeRoutineRepository(store: store))
    }

    private func makeStartViewModel() -> WorkoutStartViewModel {
        WorkoutStartViewModel(
            workoutRepository: stub, routineRepository: routines, clock: clock,
            notificationScheduler: NoopRestNotificationScheduler())
    }

    private func finishedWorkout() async throws -> Int64 {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        return try await addFinishedWorkout(
            startedAt: clock.now(), exerciseId: benchId, sets: [completedSet(weightKg: 60, reps: 8)], to: workouts)
    }

    @Test func failedStartShowsTheGenericErrorAndAllowsAnotherTry() async throws {
        let viewModel = makeStartViewModel()
        stub.setFailsWrites(true)

        viewModel.onEvent(.startTapped)
        await viewModel.lastTask?.value

        #expect(viewModel.uiState.message?.kind == .genericError)
        #expect(viewModel.uiState.isStarting == false)
        #expect(try await currentValue(workouts.observeActiveWorkout()) == nil)
    }

    @Test func failedRoutineDeleteShowsTheGenericErrorAndKeepsTheRoutine() async throws {
        let routineId = try await routines.saveRoutine(Routine(name: "Push"))
        let viewModel = makeStartViewModel()
        let observation = Task { await viewModel.observeRoutines() }
        defer { observation.cancel() }
        try await eventually { viewModel.uiState.routines?.count == 1 }
        routines.setFailsWrites(true)

        viewModel.onEvent(.deleteRoutineTapped(id: routineId))
        viewModel.onEvent(.deleteConfirmed)
        await viewModel.lastTask?.value

        #expect(viewModel.uiState.message?.kind == .genericError)
        #expect(viewModel.uiState.routines?.map(\.name) == ["Push"])
    }

    @Test func failedSaveAsRoutineFromTheStartScreenShowsTheGenericError() async throws {
        let workoutId = try await finishedWorkout()
        let viewModel = makeStartViewModel()
        routines.setFailsWrites(true)

        viewModel.onEvent(.saveAsRoutineTapped(workoutId: workoutId, name: "Push"))
        viewModel.onEvent(.saveAsRoutineConfirmed)
        await viewModel.lastTask?.value

        #expect(viewModel.uiState.message?.kind == .genericError)
        viewModel.onEvent(.messageShown(id: try #require(viewModel.uiState.message?.id)))
        #expect(viewModel.uiState.message == nil)
    }

    @Test func failedSaveAsRoutineFromTheDetailShowsTheGenericError() async throws {
        let workoutId = try await finishedWorkout()
        let viewModel = WorkoutDetailViewModel(
            workoutId: workoutId, workoutRepository: stub, routineRepository: routines,
            locale: Locale(identifier: "en"))
        let observation = Task { await viewModel.observeWorkout() }
        defer { observation.cancel() }
        try await eventually {
            if case .loaded = viewModel.uiState.content { true } else { false }
        }
        routines.setFailsWrites(true)

        viewModel.onEvent(.saveAsRoutineTapped)
        viewModel.routineName = "Push"
        viewModel.onEvent(.saveAsRoutineConfirmed)
        await viewModel.lastTask?.value

        #expect(viewModel.uiState.message?.kind == .genericError)
    }

    @Test func detailReadFailureBeforeAnyValueShowsTheLoadError() async throws {
        let workoutId = try await finishedWorkout()
        stub.setFailsWorkoutRead(true)
        let viewModel = WorkoutDetailViewModel(
            workoutId: workoutId, workoutRepository: stub, routineRepository: routines,
            locale: Locale(identifier: "en"))

        await viewModel.observeWorkout()

        #expect(viewModel.uiState.content == .loadFailed)
    }

    @Test func failedRoutineSaveKeepsTheEditorOpenWithAnError() async throws {
        let viewModel = RoutineEditorViewModel(
            routineId: nil, routineRepository: routines, exerciseRepository: exercises,
            locale: Locale(identifier: "en_US"))
        viewModel.name = "Push"
        viewModel.onEvent(.exercisesPicked([try await addLibraryExercise("Bench Press", to: exercises)]))
        await viewModel.lastTask?.value
        routines.setFailsWrites(true)

        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        #expect(viewModel.uiState.errorMessageId != nil)
        #expect(viewModel.uiState.isClosed == false)
        #expect(viewModel.uiState.isSaving == false)
    }
}
