import Domain
import Foundation
import TestSupport
import Testing

/// `ExportWorkoutsCsv`: depodaki bitmiş antrenmanları okur ve `WorkoutCsv` ile biçimler (biçimin ayrıntıları
/// `WorkoutCsvTests`'te).
struct ExportWorkoutsCsvTests {
    private let store = InMemoryStore()
    private let exercises: FakeExerciseRepository
    private let workouts: FakeWorkoutRepository
    private let utc = TimeZone(identifier: "UTC") ?? .gmt
    /// 2026-12-01 15:00 UTC.
    private let start = Date(timeIntervalSince1970: 1_796_137_200)

    init() {
        exercises = FakeExerciseRepository(store: store)
        workouts = FakeWorkoutRepository(store: store, clock: .fixed(start))
    }

    private var export: ExportWorkoutsCsv { ExportWorkoutsCsv(repository: workouts) }

    private func addExercise(name: String, nameTr: String?) async throws -> Int64 {
        try await exercises.addExercise(
            Exercise(
                name: name, nameTr: nameTr, muscleGroup: .chest, equipment: .barbell, type: .weightReps,
                isCustom: false
            )
        )
    }

    /// `startedAt`'te başlayıp bir saat süren, `exerciseId`'den bir tamamlanmış (50 kg × 5) ve bir tamamlanmamış seti
    /// olan antrenman; `finish == false` ise devam eder.
    private func workout(startedAt: Date, exerciseId: Int64, finish: Bool = true) async throws -> Int64 {
        let id = try await workouts.createWorkout(startedAt: startedAt, name: nil)
        let workoutExerciseId = try await workouts.addExercise(
            workoutId: id, exerciseId: exerciseId, targetReps: nil, restSec: nil
        )
        _ = try await workouts.addSet(
            workoutExerciseId: workoutExerciseId,
            set: WorkoutSet(position: 0, weightKg: 50, reps: 5, completed: true)
        )
        _ = try await workouts.addSet(
            workoutExerciseId: workoutExerciseId,
            set: WorkoutSet(position: 0, weightKg: 60, reps: 5, completed: false)
        )
        if finish {
            try await workouts.finishWorkout(id: id, finishedAt: startedAt.addingTimeInterval(3_600))
        }
        return id
    }

    @Test func exportsFinishedWorkoutsOldestFirstWithoutTheActiveWorkout() async throws {
        let bench = try await addExercise(name: "Bench Press", nameTr: "Göğüs Presi")
        let newer = try await workout(startedAt: start.addingTimeInterval(86_400), exerciseId: bench)
        let older = try await workout(startedAt: start, exerciseId: bench)
        _ = try await workout(startedAt: start.addingTimeInterval(2 * 86_400), exerciseId: bench, finish: false)

        let result = try await export(timeZone: utc, locale: Locale(identifier: "tr_TR"))

        #expect(result.workoutCount == 2)
        #expect(
            result.text == "\u{FEFF}" + WorkoutCsv.header.joined(separator: ",") + "\r\n"
                + "\(older),2026-12-01,15:00,16:00,60,,,Göğüs Presi,WEIGHT_REPS,1,50,5,,\r\n"
                + "\(newer),2026-12-02,15:00,16:00,60,,,Göğüs Presi,WEIGHT_REPS,1,50,5,,\r\n"
        )
    }

    @Test func archivedExercisesKeepTheirNames() async throws {
        let bench = try await addExercise(name: "Bench Press", nameTr: nil)
        _ = try await workout(startedAt: start, exerciseId: bench)
        // Antrenmanda kullanıldığı için arşivlenir.
        #expect(try await exercises.deleteOrArchive(id: bench) == .archived)

        let result = try await export(timeZone: utc, locale: Locale(identifier: "en_US"))

        #expect(result.text.contains(",Bench Press,WEIGHT_REPS,1,50,5,,\r\n"))
    }

    @Test func withoutFinishedWorkoutsExportsOnlyTheHeader() async throws {
        let bench = try await addExercise(name: "Bench Press", nameTr: nil)
        _ = try await workout(startedAt: start, exerciseId: bench, finish: false)

        let result = try await export(timeZone: utc, locale: Locale(identifier: "en_US"))

        let headerOnly = "\u{FEFF}" + WorkoutCsv.header.joined(separator: ",") + "\r\n"
        #expect(result == WorkoutCsvExport(text: headerOnly, workoutCount: 0))
    }
}
