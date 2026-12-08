import Foundation

/// Bir `Workout` içinde yapılan egzersiz.
public struct WorkoutExercise: Sendable, Hashable {
    /// Kaydedilene kadar `0`.
    public var id: Int64
    public var exercise: Exercise
    /// Antrenman içindeki sıra, 0'dan başlar.
    public var position: Int
    /// Set başına hedef tekrar (rutinden kopyalanır); yoksa `nil`.
    public var targetReps: Int?
    /// Setler arası dinlenme, saniye (rutinden kopyalanır); yoksa `nil`.
    public var restSec: Int?
    /// `position` artan sıralı.
    public var sets: [WorkoutSet]

    public init(
        id: Int64 = 0,
        exercise: Exercise,
        position: Int,
        targetReps: Int? = nil,
        restSec: Int? = nil,
        sets: [WorkoutSet] = []
    ) {
        self.id = id
        self.exercise = exercise
        self.position = position
        self.targetReps = targetReps
        self.restSec = restSec
        self.sets = sets
    }
}
