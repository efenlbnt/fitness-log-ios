import Foundation

/// Bitmiş antrenmandan yeni rutin (spec §6 "Rutin olarak kaydet"): her egzersiz için `targetSets` = set sayısı
/// (aralığa sıkıştırılır: Android'de 12 set yazılabiliyordu), `targetReps` = ilk setin `reps`'i (DURATION'da `nil`),
/// `restSec` = antrenman egzersizinin `restSec`'i. `SaveRoutine` üzerinden kaydeder. Antrenman yoksa `nil`
/// (`NOT_FOUND` yarışı; çökme yok).
public struct SaveWorkoutAsRoutine: Sendable {
    private let workoutRepository: any WorkoutRepository
    private let saveRoutine: SaveRoutine

    public init(workoutRepository: any WorkoutRepository, routineRepository: any RoutineRepository) {
        self.workoutRepository = workoutRepository
        self.saveRoutine = SaveRoutine(repository: routineRepository)
    }

    /// Yeni rutinin id'sini döndürür; antrenman yoksa hiçbir şey yazmaz ve `nil` döner. Geçersiz `name`
    /// `RoutineNameError` fırlatır. Egzersizler antrenmandaki sırayı korur (`position` 0'dan yeniden numaralanır).
    public func callAsFunction(workoutId: Int64, name: String) async throws -> Int64? {
        var workout: Workout?
        for try await value in workoutRepository.observeWorkout(id: workoutId) {
            workout = value
            break
        }
        guard let workout else { return nil }
        let routine = Routine(
            name: name,
            exercises: workout.exercises.map { workoutExercise in
                RoutineExercise(
                    exercise: workoutExercise.exercise,
                    position: workoutExercise.position,
                    targetSets: workoutExercise.sets.count,
                    targetReps: workoutExercise.sets.first?.reps,
                    restSec: workoutExercise.restSec
                )
            }
        )
        return try await saveRoutine(routine)
    }
}
