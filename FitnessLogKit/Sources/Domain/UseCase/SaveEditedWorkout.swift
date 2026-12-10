import Foundation

/// Düzenlenmiş bir antrenmanı kaydetme denemesinin sonucu.
public enum SaveEditedWorkoutResult: Sendable, Hashable {
    /// Düzenlemeler kaydedildi.
    case saved
    /// Hiçbir şey kaydedilmedi: hiçbir egzersizde set kalmadı. UI antrenmanı silmeyi önerebilir.
    case noSets
    /// Hiçbir şey kaydedilmedi: bir sette egzersiz tipinin gerektirdiği değer eksik (`WorkoutSet.missingFields(for:)`).
    case missingValues
}

/// Düzenlenmiş antrenmanı kaydeder (spec §7; Android `SaveEditedWorkoutUseCase` ile aynı kurallar): setsiz
/// egzersizleri çıkarır, egzersiz ve set `position`'larını dizi sırasıyla 0..n-1 yeniden numaralar, her seti
/// tamamlanmış işaretler (bitmiş antrenmanda yalnızca tamamlanmış set olur), ad/not'u kırpar (boş → `nil`) ve
/// `repository.saveEditedWorkout`'u çağırır.
public struct SaveEditedWorkout: Sendable {
    private let repository: any WorkoutRepository

    public init(repository: any WorkoutRepository) {
        self.repository = repository
    }

    /// Kırpma boşluk ve satır sonlarını kapsar. Kaydetme kuralları: `WorkoutRepository.saveEditedWorkout(_:)`.
    public func callAsFunction(_ workout: Workout) async throws -> SaveEditedWorkoutResult {
        let exercises = workout.exercises.filter { !$0.sets.isEmpty }
        guard !exercises.isEmpty else { return .noSets }
        let hasMissingValues = exercises.contains { exercise in
            exercise.sets.contains { !$0.missingFields(for: exercise.exercise.type).isEmpty }
        }
        guard !hasMissingValues else { return .missingValues }
        var workout = workout
        workout.name = Self.trimmedOrNil(workout.name)
        workout.note = Self.trimmedOrNil(workout.note)
        workout.exercises =
            exercises
            .enumerated()
            .map { index, exercise in
                var exercise = exercise
                exercise.position = index
                exercise.sets = exercise.sets.enumerated().map { setIndex, set in
                    var set = set
                    set.position = setIndex
                    set.completed = true
                    return set
                }
                return exercise
            }
        try await repository.saveEditedWorkout(workout)
        return .saved
    }

    private static func trimmedOrNil(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}
