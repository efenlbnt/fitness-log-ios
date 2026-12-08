import Foundation

/// Bir `Routine` içinde planlanan egzersiz.
public struct RoutineExercise: Sendable, Hashable {
    /// Kaydedilene kadar `0`.
    public var id: Int64
    public var exercise: Exercise
    /// Rutin içindeki sıra, 0'dan başlar.
    public var position: Int
    /// Rutinden antrenman başlatılınca oluşturulacak set sayısı.
    public var targetSets: Int
    /// Set başına isteğe bağlı hedef tekrar.
    public var targetReps: Int?
    /// Setler arası isteğe bağlı dinlenme, saniye.
    public var restSec: Int?

    public init(
        id: Int64 = 0,
        exercise: Exercise,
        position: Int,
        targetSets: Int,
        targetReps: Int? = nil,
        restSec: Int? = nil
    ) {
        self.id = id
        self.exercise = exercise
        self.position = position
        self.targetSets = targetSets
        self.targetReps = targetReps
        self.restSec = restSec
    }
}
