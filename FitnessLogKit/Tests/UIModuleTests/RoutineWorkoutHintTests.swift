import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Rutinden başlatılan antrenmanda ipucu (spec §5): boş setlerin ipucu tekrarı `targetReps`'tir; önceki antrenmanın
/// eksik kalan setlerinde de (üstteki boş setten) hedef tekrar görünür.
@MainActor
struct RoutineWorkoutHintTests {
    private let store = InMemoryStore()
    private let workouts: FakeWorkoutRepository
    private let exercises: FakeExerciseRepository
    private let routines: FakeRoutineRepository
    private let clock = AppClock.fixed(Date(timeIntervalSince1970: 1_700_000_000))

    init() {
        workouts = FakeWorkoutRepository(store: store)
        exercises = FakeExerciseRepository(store: store)
        routines = FakeRoutineRepository(store: store)
    }

    /// Push-Up (BODYWEIGHT_REPS) 3 × 8 rutininden antrenman başlatır; Push-Up'ın id'si.
    private func startPushUpRoutine(previousSets: [WorkoutSet] = []) async throws -> Int64 {
        let pushUpId = try await addLibraryExercise("Push-Up", type: .bodyweightReps, to: exercises)
        if !previousSets.isEmpty {
            try await addFinishedWorkout(
                startedAt: clock.now().addingTimeInterval(-86_400), exerciseId: pushUpId, sets: previousSets,
                to: workouts)
        }
        let pushUp = try #require(try await firstValue(exercises.observeExercises())?.first { $0.id == pushUpId })
        let routineId = try await routines.saveRoutine(
            Routine(
                name: "Push Day",
                exercises: [RoutineExercise(exercise: pushUp, position: 0, targetSets: 3, targetReps: 8)]))
        _ = try #require(try await StartWorkoutFromRoutine(repository: workouts, clock: clock)(routineId: routineId))
        return pushUpId
    }

    private func observedActiveWorkout() async throws -> ActiveWorkout {
        let recorder = Recorder(ObserveActiveWorkout(repository: workouts)())
        defer { recorder.cancel() }
        try await eventually { recorder.last??.workout.exercises.isEmpty == false }
        return try #require(recorder.last.flatMap { $0 })
    }

    @Test func everyEmptySetHintsTheTargetReps() async throws {
        _ = try await startPushUpRoutine()

        let active = try await observedActiveWorkout()

        let pushUp = try #require(active.workout.exercises.first)
        #expect(pushUp.sets.count == 3)
        let hints = pushUp.sets.indices.map { active.hint(for: pushUp, setIndex: $0) }
        #expect(hints.map { $0?.reps } == [8, 8, 8])
        #expect(hints.map { $0?.weightKg } == [nil, nil, nil])
    }

    @Test func setsBeyondThePreviousWorkoutStillHintTheTargetReps() async throws {
        let pushUpId = try await startPushUpRoutine(previousSets: [completedSet(reps: 12), completedSet(reps: 10)])

        let active = try await observedActiveWorkout()

        #expect(active.previousSets[pushUpId]?.count == 2)
        let pushUp = try #require(active.workout.exercises.first)
        let hints = pushUp.sets.indices.map { active.hint(for: pushUp, setIndex: $0) }
        #expect(hints.map { $0?.reps } == [12, 10, 8])
    }

    @Test func viewModelShowsTheTargetRepsHintOnEverySetAndCompletesWithIt() async throws {
        _ = try await startPushUpRoutine()
        let viewModel = ActiveWorkoutViewModel(
            repository: workouts, clock: clock,
            restTimer: RestTimer(clock: clock, scheduler: NoopRestNotificationScheduler()),
            locale: Locale(identifier: "en_US"))
        let observation = Task { await viewModel.observeActiveWorkout() }
        defer { observation.cancel() }
        try await eventually { activeUi(viewModel) != nil }

        let sets = try #require(activeUi(viewModel)?.exercises.first?.sets)
        #expect(sets.map { $0.hint?.reps } == [8, 8, 8])

        // Üçüncü set boşken tamamlanınca ipucundaki hedef tekrar kaydedilir.
        viewModel.onEvent(.completeTapped(setId: sets[2].id))
        await viewModel.lastWrite?.value
        let stored = try #require(try await currentValue(workouts.observeActiveWorkout())?.exercises.first?.sets)
        #expect(stored[2].reps == 8)
        #expect(stored[2].completed)
    }

    private func activeUi(_ viewModel: ActiveWorkoutViewModel) -> ActiveWorkoutUi? {
        guard case .active(let active) = viewModel.uiState.content else { return nil }
        return active
    }
}
