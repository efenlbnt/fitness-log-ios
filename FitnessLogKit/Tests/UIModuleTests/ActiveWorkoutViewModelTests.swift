import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Aktif antrenman ekranının temel akışları: başlatma, anında yazma, bitirme ve süre biçimi. Ayrıntılı durum
/// geçişleri `ActiveWorkoutViewModelStateTests`'te.
@MainActor
struct ActiveWorkoutViewModelTests {
    private let store = InMemoryStore()
    private let workouts: FakeWorkoutRepository
    private let exercises: FakeExerciseRepository
    private let clock = AppClock.fixed(Date(timeIntervalSince1970: 1_000_000))
    private let restTimer: RestTimer
    private let viewModel: ActiveWorkoutViewModel

    init() {
        workouts = FakeWorkoutRepository(store: store)
        exercises = FakeExerciseRepository(store: store)
        restTimer = RestTimer(clock: clock, scheduler: NoopRestNotificationScheduler())
        viewModel = ActiveWorkoutViewModel(
            repository: workouts, clock: clock, restTimer: restTimer, locale: Locale(identifier: "en_US"))
    }

    @Test func startShowsActiveWorkout() async throws {
        let observation = Task { await viewModel.observeActiveWorkout() }
        defer { observation.cancel() }
        try await eventually { viewModel.uiState.content == .noActiveWorkout }

        let start = WorkoutStartViewModel(
            workoutRepository: workouts, routineRepository: FakeRoutineRepository(store: store), clock: clock,
            notificationScheduler: NoopRestNotificationScheduler())
        start.onEvent(.startTapped)
        await start.lastTask?.value

        try await eventually { activeWorkout != nil }
        #expect(activeWorkout?.startedAt == clock.now())
        #expect(activeWorkout?.exercises.isEmpty == true)
    }

    @Test func everyEditIsWrittenRightAway() async throws {
        let (observation, setId) = try await activeWorkoutWithBenchPress()
        defer { observation.cancel() }

        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "100"))
        await viewModel.lastWrite?.value
        #expect(try await storedSet(id: setId)?.weightKg == 100)

        // Ayrıştırılamayan ara metin alanda kalır, değeri boş yazılır.
        viewModel.onEvent(.setTextChanged(setId: setId, field: .reps, text: "0"))
        await viewModel.lastWrite?.value
        #expect(try await storedSet(id: setId)?.reps == nil)
        #expect(viewModel.inputs[setId]?.reps == "0")
    }

    @Test func finishWithoutCompletedSetsOffersDiscard() async throws {
        let (observation, _) = try await activeWorkoutWithBenchPress()
        defer { observation.cancel() }

        viewModel.onEvent(.finishTapped)

        #expect(viewModel.uiState.dialog == .noCompletedSets)
    }

    @Test func finishingSavesAndReturnsToStart() async throws {
        let (observation, setId) = try await activeWorkoutWithBenchPress()
        defer { observation.cancel() }
        viewModel.onEvent(.addSetTapped(workoutExerciseId: try #require(activeWorkout?.exercises.first?.id)))
        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "60"))
        viewModel.onEvent(.setTextChanged(setId: setId, field: .reps, text: "5"))
        viewModel.onEvent(.completeTapped(setId: setId))
        try await eventually { activeWorkout?.exercises.first?.sets.count == 2 }
        let workoutId = try #require(activeWorkout?.workoutId)

        viewModel.onEvent(.finishTapped)
        #expect(viewModel.uiState.dialog == .confirmFinish(incompleteSetCount: 1))
        viewModel.onEvent(.finishConfirmed)
        await viewModel.lastWrite?.value

        try await eventually { viewModel.uiState.content == .noActiveWorkout }
        #expect(viewModel.uiState.message?.kind == .workoutSaved(workoutId: workoutId, name: nil))
        #expect(viewModel.uiState.saveAsRoutineOffer?.workoutId == workoutId)
        #expect(restTimer.state == nil)

        // Yeni antrenman başlayınca "Antrenman kaydedildi" (ve eylemi) kalkar.
        _ = try await StartWorkout(repository: workouts, clock: clock)()
        try await eventually { activeWorkout != nil }
        #expect(viewModel.uiState.message == nil)
        #expect(viewModel.uiState.saveAsRoutineOffer == nil)
    }

    /// "Rutin olarak kaydet" yalnız başlat ekranında sunulur.
    @Test func saveAsRoutineIsOfferedOnlyOnTheStartScreen() {
        let message = WorkoutMessage(kind: .workoutSaved(workoutId: 7, name: "Push"), id: 0)
        let onStart = ActiveWorkoutUiState(content: .noActiveWorkout, message: message)
        #expect(onStart.saveAsRoutineOffer?.workoutId == 7)
        #expect(onStart.saveAsRoutineOffer?.name == "Push")
        #expect(ActiveWorkoutUiState(content: .loading, message: message).saveAsRoutineOffer == nil)
        let active = ActiveWorkoutUi(workoutId: 8, name: nil, startedAt: clock.now(), exercises: [])
        #expect(ActiveWorkoutUiState(content: .active(active), message: message).saveAsRoutineOffer == nil)
        let error = WorkoutMessage(kind: .genericError, id: 1)
        #expect(ActiveWorkoutUiState(content: .noActiveWorkout, message: error).saveAsRoutineOffer == nil)
    }

    @Test(arguments: [
        (0, "0:00"), (59, "0:59"), (754, "12:34"), (3_600, "1:00:00"), (3_723, "1:02:03"), (-5, "0:00"),
    ])
    func elapsedTimeFormat(seconds: Int, expected: String) {
        #expect(formatElapsed(seconds: seconds) == expected)
    }

    // MARK: - Yardımcılar

    private var activeWorkout: ActiveWorkoutUi? {
        guard case .active(let workout) = viewModel.uiState.content else { return nil }
        return workout
    }

    private var firstSet: SetRowUi? { activeWorkout?.exercises.first?.sets.first }

    /// Bench Press'li (tek boş set) devam eden antrenman; gözlem görevi ve setin id'si.
    private func activeWorkoutWithBenchPress() async throws -> (Task<Void, Never>, Int64) {
        let exerciseId = try await exercises.addExercise(
            Exercise(name: "Bench Press", muscleGroup: .chest, equipment: .barbell, type: .weightReps, isCustom: false)
        )
        _ = try await StartWorkout(repository: workouts, clock: clock)()
        let observation = Task { await viewModel.observeActiveWorkout() }
        try await eventually { activeWorkout != nil }
        viewModel.onEvent(.exercisesPicked([exerciseId]))
        await viewModel.lastWrite?.value
        try await eventually { firstSet != nil }
        return (observation, try #require(firstSet?.id))
    }

    private func storedSet(id: Int64) async throws -> WorkoutSet? {
        guard case .some(let workout?) = try await firstValue(workouts.observeActiveWorkout()) else { return nil }
        return workout.exercises.flatMap(\.sets).first { $0.id == id }
    }
}
