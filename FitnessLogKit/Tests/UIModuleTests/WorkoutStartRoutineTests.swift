import Domain
import Foundation
import Synchronization
import TestSupport
import Testing

@testable import UI

/// Başlat ekranındaki rutinler: kartlar, rutinden başlatma, silme ve "Rutin olarak kaydet".
@MainActor
struct WorkoutStartRoutineTests {
    private let store = InMemoryStore()
    private let exercises: FakeExerciseRepository
    private let workouts: FakeWorkoutRepository
    private let routines: FakeRoutineRepository
    private let clock = AppClock.fixed(Date(timeIntervalSince1970: 1_000_000))
    private let scheduler = CountingScheduler()
    private let viewModel: WorkoutStartViewModel

    init() {
        exercises = FakeExerciseRepository(store: store)
        workouts = FakeWorkoutRepository(store: store)
        routines = FakeRoutineRepository(store: store)
        viewModel = WorkoutStartViewModel(
            workoutRepository: workouts, routineRepository: routines, clock: clock, notificationScheduler: scheduler,
            locale: Locale(identifier: "tr_TR"))
    }

    /// "Push" rutini: Bench Press 4 × 8, 120 sn dinlenme + Plank 2 set.
    private func addPushRoutine() async throws -> Int64 {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let plankId = try await addLibraryExercise("Plank", type: .duration, to: exercises)
        let library = try #require(try await firstValue(exercises.observeExercises()))
        let bench = try #require(library.first { $0.id == benchId })
        let plank = try #require(library.first { $0.id == plankId })
        return try await routines.saveRoutine(
            Routine(
                name: "Push",
                exercises: [
                    RoutineExercise(exercise: bench, position: 0, targetSets: 4, targetReps: 8, restSec: 120),
                    RoutineExercise(exercise: plank, position: 1, targetSets: 2),
                ]))
    }

    private func activeWorkout() async throws -> Workout? {
        guard case .some(let active?) = try await firstValue(workouts.observeActiveWorkout()) else { return nil }
        return active
    }

    @Test func routinesAreListedByNameInTheAppLanguage() async throws {
        _ = try await routines.saveRoutine(Routine(name: "Üst vücut"))
        _ = try await routines.saveRoutine(Routine(name: "bacak"))
        _ = try await routines.saveRoutine(Routine(name: "Ulus"))
        _ = try await addPushRoutine()
        let observation = Task { await viewModel.observeRoutines() }
        defer { observation.cancel() }

        try await eventually { viewModel.uiState.routines?.count == 4 }

        // Türkçe sıralamada "Ü", "U"dan sonra gelir (NOCASE ASCII sırası "Ü"yü sona atardı).
        #expect(viewModel.uiState.routines?.map(\.name) == ["bacak", "Push", "Ulus", "Üst vücut"])
        #expect(viewModel.uiState.routines?[1].exerciseNames == ["Bench Press", "Plank"])
    }

    @Test func startingARoutineRequestsAuthorizationAndCopiesIt() async throws {
        let routineId = try await addPushRoutine()

        viewModel.onEvent(.startRoutineTapped(id: routineId))
        await viewModel.lastTask?.value

        #expect(scheduler.requests.withLock { $0 } == 1)
        let workout = try #require(try await activeWorkout())
        #expect(workout.name == "Push")
        #expect(workout.startedAt == clock.now())
        #expect(workout.exercises.map(\.exercise.name) == ["Bench Press", "Plank"])
        #expect(workout.exercises.map(\.sets.count) == [4, 2])
        #expect(workout.exercises.map(\.targetReps) == [8, nil])
        #expect(workout.exercises.map(\.restSec) == [120, nil])
        #expect(viewModel.uiState.isStarting == false)
        #expect(viewModel.uiState.message == nil)
    }

    @Test func startingAMissingRoutineDoesNothing() async throws {
        viewModel.onEvent(.startRoutineTapped(id: 42))
        await viewModel.lastTask?.value

        #expect(try await activeWorkout() == nil)
        #expect(viewModel.uiState.message == nil)
    }

    @Test func deletingAsksFirstThenDeletes() async throws {
        let routineId = try await addPushRoutine()
        let observation = Task { await viewModel.observeRoutines() }
        defer { observation.cancel() }
        try await eventually { viewModel.uiState.routines?.count == 1 }

        viewModel.onEvent(.deleteRoutineTapped(id: routineId))
        #expect(viewModel.uiState.pendingDeletion?.name == "Push")
        viewModel.onEvent(.deleteCancelled)
        #expect(viewModel.uiState.pendingDeletion == nil)

        viewModel.onEvent(.deleteRoutineTapped(id: routineId))
        viewModel.onEvent(.deleteConfirmed)
        await viewModel.lastTask?.value

        try await eventually { viewModel.uiState.routines?.isEmpty == true }
        #expect(viewModel.uiState.pendingDeletion == nil)
    }

    @Test func saveAsRoutineValidatesTheNameAndSaves() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let workoutId = try await addFinishedWorkout(
            startedAt: clock.now(), exerciseId: benchId,
            sets: [completedSet(weightKg: 60, reps: 8), completedSet(weightKg: 60, reps: 6)], to: workouts)

        viewModel.onEvent(.saveAsRoutineTapped(workoutId: workoutId, name: "Push"))
        #expect(viewModel.routineName == "Push")
        viewModel.routineName = "   "
        viewModel.onEvent(.saveAsRoutineConfirmed)
        #expect(viewModel.uiState.saveAsRoutine?.nameError == .empty)

        viewModel.routineName = "Push B"
        #expect(viewModel.uiState.saveAsRoutine?.nameError == nil)
        viewModel.onEvent(.saveAsRoutineConfirmed)
        #expect(viewModel.uiState.saveAsRoutine == nil)
        await viewModel.lastTask?.value

        #expect(viewModel.uiState.message?.kind == .routineSaved)
        let routine = try #require(try await firstValue(routines.observeRoutines())?.first)
        #expect(routine.name == "Push B")
        #expect(routine.exercises.map(\.targetSets) == [2])
        #expect(routine.exercises.map(\.targetReps) == [8])
    }

    @Test func startingClearsAPendingMessageAndDropsALateRoutineSaved() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let workoutId = try await addFinishedWorkout(
            startedAt: clock.now(), exerciseId: benchId, sets: [completedSet(weightKg: 60, reps: 8)], to: workouts)

        // Kaydedilmiş mesaj, yeni antrenman başlayınca kalkar.
        viewModel.onEvent(.saveAsRoutineTapped(workoutId: workoutId, name: "Push"))
        viewModel.onEvent(.saveAsRoutineConfirmed)
        await viewModel.saveTask?.value
        #expect(viewModel.uiState.message?.kind == .routineSaved)
        viewModel.onEvent(.startTapped)
        #expect(viewModel.uiState.message == nil)
        await viewModel.lastTask?.value
        try await workouts.deleteWorkout(id: try #require(try await activeWorkout()).id)

        // Kaydetme sürerken antrenman başlarsa, sonradan biten kaydetmenin mesajı gösterilmez.
        viewModel.onEvent(.saveAsRoutineTapped(workoutId: workoutId, name: "Push 2"))
        viewModel.onEvent(.saveAsRoutineConfirmed)
        let pendingSave = try #require(viewModel.saveTask)
        viewModel.onEvent(.startTapped)
        await pendingSave.value
        await viewModel.lastTask?.value

        #expect(try await firstValue(routines.observeRoutines())?.count == 2)
        #expect(viewModel.uiState.message == nil)
    }

    @Test func saveAsRoutineForADeletedWorkoutShowsNothing() async throws {
        viewModel.onEvent(.saveAsRoutineTapped(workoutId: 42, name: nil))
        #expect(viewModel.routineName.isEmpty)
        viewModel.routineName = "Push"

        viewModel.onEvent(.saveAsRoutineConfirmed)
        await viewModel.lastTask?.value

        #expect(viewModel.uiState.message == nil)
        #expect(try await firstValue(routines.observeRoutines()) == [])
    }
}

/// İzin isteklerini sayan, izni vermeyen planlayıcı.
private final class CountingScheduler: RestNotificationScheduler {
    let requests = Mutex(0)

    func requestAuthorizationIfNeeded() async {
        requests.withLock { $0 += 1 }
    }

    func schedule(at date: Date) {}
    func cancel() {}
}
