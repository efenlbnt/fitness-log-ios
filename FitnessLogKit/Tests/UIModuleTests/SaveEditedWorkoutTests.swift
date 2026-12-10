import Domain
import Foundation
import TestSupport
import Testing

/// `SaveEditedWorkout` fake repository'yle (spec §7): kırpma, setsiz egzersizin çıkarılması, yeniden numaralama,
/// setlerin tamamlanmış işaretlenmesi; `.noSets` / `.missingValues`'ta hiçbir şey yazılmaz. Repository'nin kaydetme
/// kuralları sözleşme testlerinde (`WorkoutHistoryContractTests`). `DomainTests` `TestSupport`'a bağlı olmadığı için
/// bu dosya `UIModuleTests`'tedir.
@MainActor
struct SaveEditedWorkoutTests {
    private let store = InMemoryStore()
    private let exercises: FakeExerciseRepository
    private let workouts: FakeWorkoutRepository
    private let saveEdited: SaveEditedWorkout

    init() {
        exercises = FakeExerciseRepository(store: store)
        workouts = FakeWorkoutRepository(store: store)
        saveEdited = SaveEditedWorkout(repository: workouts)
    }

    /// `type` tipli tek egzersizli, `set` içeren bitmiş antrenman; saklanan hali.
    private func storedWorkout(type: ExerciseType = .weightReps, set: WorkoutSet) async throws -> Workout {
        let exerciseId = try await addLibraryExercise("Exercise", type: type, to: exercises)
        let id = try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 12, 3, hour: 18), exerciseId: exerciseId, sets: [set], to: workouts)
        return try #require(try await stored(id))
    }

    private func stored(_ id: Int64) async throws -> Workout? {
        try await currentValue(workouts.observeWorkout(id: id))
    }

    @Test func removesEmptyExercisesRenumbersAndMarksEverySetCompleted() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let pullUpId = try await addLibraryExercise("Pull-Up", type: .bodyweightReps, to: exercises)
        let plankId = try await addLibraryExercise("Plank", type: .duration, to: exercises)
        let id = try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 12, 3, hour: 18), exerciseId: benchId,
            sets: [completedSet(weightKg: 100, reps: 5), completedSet(weightKg: 80, reps: 8)], to: workouts)
        let pullUpRow = try await workouts.addExercise(
            workoutId: id, exerciseId: pullUpId, targetReps: nil, restSec: nil)
        _ = try await workouts.addSet(workoutExerciseId: pullUpRow, set: completedSet(reps: 10))
        let plankRow = try await workouts.addExercise(workoutId: id, exerciseId: plankId, targetReps: nil, restSec: nil)
        _ = try await workouts.addSet(workoutExerciseId: plankRow, set: completedSet(durationSec: 60))
        var edited = try #require(try await stored(id))
        let keptBenchSet = edited.exercises[0].sets[1]

        // Bench'in ilk seti silinir, Pull-Up'ın tek seti silinir, Plank'e tamamlanmamış yeni set eklenir.
        edited.exercises[0].sets.removeFirst()
        edited.exercises[1].sets = []
        edited.exercises[2].sets.append(WorkoutSet(position: 7, durationSec: 45, completed: false))

        #expect(try await saveEdited(edited) == .saved)

        let saved = try #require(try await stored(id))
        #expect(saved.exercises.map(\.exercise.name) == ["Bench Press", "Plank"])
        #expect(saved.exercises.map(\.position) == [0, 1])
        #expect(saved.exercises[0].sets.map(\.id) == [keptBenchSet.id])
        #expect(saved.exercises[0].sets.map(\.position) == [0])
        #expect(saved.exercises[1].sets.map(\.durationSec) == [60, 45])
        #expect(saved.exercises[1].sets.map(\.position) == [0, 1])
        #expect(saved.exercises.flatMap(\.sets).map(\.completed) == [true, true, true])
    }

    @Test(
        arguments: [
            ("  Push day \n", "Push day"),
            ("Push", "Push"),
            ("", nil),
            (" \n\t ", nil),
            (nil, nil),
        ] as [(String?, String?)])
    func nameAndNoteAreTrimmedAndBlankBecomesNil(input: String?, expected: String?) async throws {
        var edited = try await storedWorkout(set: completedSet(weightKg: 60, reps: 8))
        edited.name = input
        edited.note = input

        #expect(try await saveEdited(edited) == .saved)

        let saved = try #require(try await stored(edited.id))
        #expect(saved.name == expected)
        #expect(saved.note == expected)
    }

    @Test func noSetsLeftWritesNothing() async throws {
        let original = try await storedWorkout(set: completedSet(weightKg: 60, reps: 8))
        var edited = original
        edited.name = "Renamed"
        edited.exercises[0].sets = []

        #expect(try await saveEdited(edited) == .noSets)

        #expect(try await stored(original.id) == original)
    }

    /// Tip bazında zorunlu değerler: WEIGHT_REPS ağırlık + tekrar, BODYWEIGHT yalnız tekrar (ek ağırlık opsiyonel),
    /// DURATION yalnız süre.
    @Test(arguments: [
        (ExerciseType.weightReps, WorkoutSet(position: 0, reps: 8), SaveEditedWorkoutResult.missingValues),
        (.weightReps, WorkoutSet(position: 0, weightKg: 60), .missingValues),
        (.weightReps, WorkoutSet(position: 0, weightKg: 60, reps: 8), .saved),
        (.bodyweightReps, WorkoutSet(position: 0, reps: 10), .saved),
        (.bodyweightReps, WorkoutSet(position: 0, weightKg: 10), .missingValues),
        (.duration, WorkoutSet(position: 0, durationSec: 30), .saved),
        (.duration, WorkoutSet(position: 0, weightKg: 60, reps: 8), .missingValues),
    ])
    func requiredValuesDependOnTheExerciseType(
        type: ExerciseType, values: WorkoutSet, expected: SaveEditedWorkoutResult
    ) async throws {
        let original = try await storedWorkout(type: type, set: completedSet(weightKg: 1, reps: 1, durationSec: 1))
        var edited = original
        edited.name = "Renamed"
        let setId = edited.exercises[0].sets[0].id
        edited.exercises[0].sets[0] = values
        edited.exercises[0].sets[0].id = setId

        #expect(try await saveEdited(edited) == expected)

        let saved = try #require(try await stored(original.id))
        if expected == .saved {
            #expect(saved.name == "Renamed")
            #expect(saved.exercises[0].sets.map(\.weightKg) == [values.weightKg])
        } else {
            #expect(saved == original)
        }
    }

    @Test func aMissingValueInOneExerciseWritesNothingForTheOthers() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let squatId = try await addLibraryExercise("Squat", to: exercises)
        let id = try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 12, 3, hour: 18), exerciseId: benchId,
            sets: [completedSet(weightKg: 100, reps: 5)], to: workouts)
        let squatRow = try await workouts.addExercise(workoutId: id, exerciseId: squatId, targetReps: nil, restSec: nil)
        _ = try await workouts.addSet(workoutExerciseId: squatRow, set: completedSet(weightKg: 120, reps: 5))
        let original = try #require(try await stored(id))
        var edited = original
        edited.exercises[0].sets[0].weightKg = 105
        edited.exercises[1].sets[0].reps = nil

        #expect(try await saveEdited(edited) == .missingValues)

        #expect(try await stored(id) == original)
    }
}
