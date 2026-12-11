import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Aktif antrenmanda ayarların etkisi: ağırlık birimi (giriş seçili birimde, saklanan kg; birim değişimi yalnız
/// metni yeniden yazar) ve varsayılan dinlenme (spec §5, §10).
@MainActor
struct ActiveWorkoutSettingsTests {
    private let store = InMemoryStore()
    private let workouts: FakeWorkoutRepository
    private let exercises: FakeExerciseRepository
    private let settings = FakeSettingsRepository()
    private let clock = AppClock.fixed(Date(timeIntervalSince1970: 1_000_000))
    private let restTimer: RestTimer
    private let viewModel: ActiveWorkoutViewModel

    init() {
        workouts = FakeWorkoutRepository(store: store)
        exercises = FakeExerciseRepository(store: store)
        restTimer = RestTimer(clock: clock, scheduler: NoopRestNotificationScheduler())
        viewModel = ActiveWorkoutViewModel(
            repository: workouts, clock: clock, restTimer: restTimer, settingsRepository: settings,
            locale: Locale(identifier: "en_US"))
    }

    @Test func weightTypedInPoundsIsStoredAsKg() async throws {
        let (observation, setId) = try await activeWorkoutWithOneSet()
        defer { observation.cancel() }
        viewModel.onEvent(.weightUnitChanged(.lb))

        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "135"))
        await viewModel.lastWrite?.value

        let storedKg = try #require(try await storedSet(id: setId)?.weightKg)
        #expect(abs(storedKg - 61.234_969_95) < 1e-9)
        #expect(viewModel.inputs[setId]?.weight == "135")
    }

    /// 135 lb → 61.23496995 kg → "61.23" (kg) → "135" (lb): metin yeniden yazılır, saklanan değer değişmez.
    @Test func changingTheUnitRewritesTheTextWithoutWritingOrDrift() async throws {
        let (observation, setId) = try await activeWorkoutWithOneSet()
        defer { observation.cancel() }
        viewModel.onEvent(.weightUnitChanged(.lb))
        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: "135"))
        await viewModel.lastWrite?.value
        let writeAfterTyping = viewModel.lastWrite

        viewModel.onEvent(.weightUnitChanged(.kg))
        #expect(viewModel.inputs[setId]?.weight == "61.23")
        viewModel.onEvent(.weightUnitChanged(.lb))
        #expect(viewModel.inputs[setId]?.weight == "135")

        // Birim değişimi yazma başlatmadı; saklanan kg aynı.
        #expect(viewModel.lastWrite == writeAfterTyping)
        let storedKg = try #require(try await storedSet(id: setId)?.weightKg)
        #expect(abs(storedKg - 61.234_969_95) < 1e-9)
    }

    @Test func storedWeightIsShownInTheSelectedUnitWhenFirstSeen() async throws {
        viewModel.onEvent(.weightUnitChanged(.lb))
        let (observation, setId) = try await activeWorkoutWithOneSet(set: WorkoutSet(position: 0, weightKg: 100))
        defer { observation.cancel() }

        #expect(viewModel.inputs[setId]?.weight == "220.46")
    }

    @Test func completingStartsTheDefaultRestFromTheSettings() async throws {
        settings.setDefaultRestSec(150)
        let (observation, setId) = try await activeWorkoutWithOneSet(
            set: WorkoutSet(position: 0, weightKg: 60, reps: 5))
        defer { observation.cancel() }

        viewModel.onEvent(.completeTapped(setId: setId))
        await viewModel.lastWrite?.value

        #expect(restTimer.state == RestTimerState.started(durationSec: 150, now: clock.now()))
    }

    @Test func defaultRestOffStartsNoTimer() async throws {
        settings.setDefaultRestSec(0)
        let (observation, setId) = try await activeWorkoutWithOneSet(
            set: WorkoutSet(position: 0, weightKg: 60, reps: 5))
        defer { observation.cancel() }

        viewModel.onEvent(.completeTapped(setId: setId))
        await viewModel.lastWrite?.value

        #expect(restTimer.state == nil)
    }

    // MARK: - Yardımcılar

    private var firstSetId: Int64? {
        guard case .active(let workout) = viewModel.uiState.content else { return nil }
        return workout.exercises.first?.sets.first?.id
    }

    /// Bench Press'li (tek set: `set`) devam eden antrenman; gözlem görevi ve setin id'si.
    private func activeWorkoutWithOneSet(
        set: WorkoutSet = WorkoutSet(position: 0)
    ) async throws -> (Task<Void, Never>, Int64) {
        let exerciseId = try await addLibraryExercise("Bench Press", to: exercises)
        let workoutId = try await StartWorkout(repository: workouts, clock: clock)()
        let workoutExerciseId = try await workouts.addExercise(
            workoutId: workoutId, exerciseId: exerciseId, targetReps: nil, restSec: nil)
        _ = try await workouts.addSet(workoutExerciseId: workoutExerciseId, set: set)
        let observation = Task { await viewModel.observeActiveWorkout() }
        try await eventually { firstSetId != nil }
        return (observation, try #require(firstSetId))
    }

    private func storedSet(id: Int64) async throws -> WorkoutSet? {
        guard case .some(let workout?) = try await firstValue(workouts.observeActiveWorkout()) else { return nil }
        return workout.exercises.flatMap(\.sets).first { $0.id == id }
    }
}
