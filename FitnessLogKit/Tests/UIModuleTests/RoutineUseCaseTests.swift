import Domain
import Foundation
import TestSupport
import Testing

/// Rutin use case'leri fake repository'lerle (spec §6). Saf aralık/ad kuralları `RoutineLimitsTests`'te, kopyalama
/// kuralları `WorkoutFromRoutineContractTests`'te; burada use case'in repository'lerle birlikte davranışı test edilir.
@MainActor
struct RoutineUseCaseTests {
    private let store = InMemoryStore()
    private let workouts: FakeWorkoutRepository
    private let exercises: FakeExerciseRepository
    private let routines: FakeRoutineRepository
    private let now = Date(timeIntervalSince1970: 1_700_000_000)
    private let clock: AppClock

    init() {
        workouts = FakeWorkoutRepository(store: store)
        exercises = FakeExerciseRepository(store: store)
        routines = FakeRoutineRepository(store: store)
        clock = .fixed(now)
    }

    // MARK: - SaveRoutine

    @Test func saveTrimsTheNameCoercesValuesAndRenumbersPositions() async throws {
        let bench = try await libraryExercise("Bench Press")
        let squat = try await libraryExercise("Squat")
        let plank = try await libraryExercise("Plank", type: .duration)

        let id = try await SaveRoutine(repository: routines)(
            Routine(
                name: "  Push Day \n",
                exercises: [
                    RoutineExercise(exercise: squat, position: 9, targetSets: 0, targetReps: 0, restSec: 700),
                    RoutineExercise(exercise: bench, position: 2, targetSets: 12, targetReps: 150, restSec: 90),
                    RoutineExercise(exercise: plank, position: 5, targetSets: 3, targetReps: 10, restSec: nil),
                ]
            ))

        let routine = try #require(try await savedRoutines().first)
        #expect(routine.id == id)
        #expect(routine.name == "Push Day")
        // Dizi sırası korunur; `position` 0..n-1 yeniden yazılır (verilen 9, 2, 5 yok sayılır).
        #expect(routine.exercises.map(\.exercise.id) == [squat.id, bench.id, plank.id])
        #expect(routine.exercises.map(\.position) == [0, 1, 2])
        #expect(routine.exercises.map(\.targetSets) == [1, 10, 3])
        #expect(routine.exercises.map(\.targetReps) == [1, 100, nil])
        #expect(routine.exercises.map(\.restSec) == [600, 90, nil])
    }

    @Test(arguments: [
        ("", RoutineNameError.empty),
        ("   ", .empty),
        (String(repeating: "a", count: RoutineLimits.nameMaxLength + 1), .tooLong),
    ])
    func saveWithInvalidNameThrowsAndWritesNothing(name: String, expected: RoutineNameError) async throws {
        let bench = try await libraryExercise("Bench Press")

        await #expect(throws: expected) {
            try await SaveRoutine(repository: routines)(
                Routine(name: name, exercises: [RoutineExercise(exercise: bench, position: 0, targetSets: 3)]))
        }

        #expect(try await savedRoutines().isEmpty)
    }

    // MARK: - SaveWorkoutAsRoutine

    @Test func saveWorkoutAsRoutineCopiesSetCountFirstRepsAndRestInOrder() async throws {
        let squat = try await libraryExercise("Squat")
        let bench = try await libraryExercise("Bench Press")
        let plank = try await libraryExercise("Plank", type: .duration)
        let workoutId = try await workouts.createWorkout(startedAt: now.addingTimeInterval(-3_600), name: "Legs")
        let squatEntry = try await workouts.addExercise(
            workoutId: workoutId, exerciseId: squat.id, targetReps: nil, restSec: 150)
        let benchEntry = try await workouts.addExercise(
            workoutId: workoutId, exerciseId: bench.id, targetReps: nil, restSec: nil)
        let plankEntry = try await workouts.addExercise(
            workoutId: workoutId, exerciseId: plank.id, targetReps: nil, restSec: 30)
        for reps in [5, 6, 7] {
            _ = try await workouts.addSet(workoutExerciseId: squatEntry, set: completedSet(weightKg: 100, reps: reps))
        }
        for _ in 0..<12 {
            _ = try await workouts.addSet(workoutExerciseId: benchEntry, set: completedSet(weightKg: 60, reps: 8))
        }
        // Süreli egzersizde tekrar yazılmış olsa da rutine hedef tekrar gitmez.
        _ = try await workouts.addSet(workoutExerciseId: plankEntry, set: completedSet(reps: 4, durationSec: 60))
        try await workouts.finishWorkout(id: workoutId, finishedAt: now)

        let id = try await SaveWorkoutAsRoutine(workoutRepository: workouts, routineRepository: routines)(
            workoutId: workoutId, name: " Legs B ")

        let routine = try #require(try await savedRoutines().first)
        #expect(routine.id == id)
        #expect(routine.name == "Legs B")
        #expect(routine.exercises.map(\.exercise.id) == [squat.id, bench.id, plank.id])
        #expect(routine.exercises.map(\.position) == [0, 1, 2])
        #expect(routine.exercises.map(\.targetSets) == [3, 10, 1])
        #expect(routine.exercises.map(\.targetReps) == [5, 8, nil])
        #expect(routine.exercises.map(\.restSec) == [150, nil, 30])
    }

    @Test func saveMissingWorkoutAsRoutineReturnsNilAndWritesNothing() async throws {
        let workoutId = try await workouts.createWorkout(startedAt: now, name: nil)
        try await workouts.deleteWorkout(id: workoutId)

        let id = try await SaveWorkoutAsRoutine(workoutRepository: workouts, routineRepository: routines)(
            workoutId: workoutId, name: "Push")

        #expect(id == nil)
        #expect(try await savedRoutines().isEmpty)
    }

    // MARK: - StartWorkoutFromRoutine

    @Test func startFromRoutineCreatesWorkoutStartedNow() async throws {
        let bench = try await libraryExercise("Bench Press")
        let routineId = try await routines.saveRoutine(
            Routine(
                name: "Push",
                exercises: [RoutineExercise(exercise: bench, position: 0, targetSets: 4, targetReps: 8, restSec: 60)]))

        let id = try #require(
            try await StartWorkoutFromRoutine(repository: workouts, clock: clock)(routineId: routineId))

        let active = try #require(try await activeWorkout())
        #expect(active.id == id)
        #expect(active.startedAt == now)
        #expect(active.name == "Push")
        #expect(active.exercises.map(\.sets.count) == [4])
    }

    @Test func startFromRoutineWithActiveWorkoutReturnsItsIdAndCreatesNothing() async throws {
        let bench = try await libraryExercise("Bench Press")
        let routineId = try await routines.saveRoutine(
            Routine(name: "Push", exercises: [RoutineExercise(exercise: bench, position: 0, targetSets: 3)]))
        let existing = try await workouts.createWorkout(startedAt: now.addingTimeInterval(-600), name: nil)

        let id = try await StartWorkoutFromRoutine(repository: workouts, clock: clock)(routineId: routineId)

        #expect(id == existing)
        let active = try #require(try await activeWorkout())
        #expect(active.id == existing)
        #expect(active.name == nil)
        #expect(active.exercises.isEmpty)
        #expect(try await firstValue(workouts.observeWorkout(id: existing + 1)) == .some(nil))
    }

    @Test func startFromMissingRoutineReturnsNilAndCreatesNothing() async throws {
        let id = try await StartWorkoutFromRoutine(repository: workouts, clock: clock)(routineId: 42)

        #expect(id == nil)
        #expect(try await activeWorkout() == nil)
    }

    // MARK: - Yardımcılar

    private func libraryExercise(_ name: String, type: ExerciseType = .weightReps) async throws -> Exercise {
        let id = try await addLibraryExercise(name, type: type, to: exercises)
        return try #require(try await firstValue(exercises.observeExercises())?.first { $0.id == id })
    }

    private func savedRoutines() async throws -> [Routine] {
        try #require(try await firstValue(routines.observeRoutines()))
    }

    private func activeWorkout() async throws -> Workout? {
        try await currentValue(workouts.observeActiveWorkout())
    }
}
