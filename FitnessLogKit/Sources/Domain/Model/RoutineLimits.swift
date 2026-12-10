import Foundation

/// Rutin değer aralıkları (spec §6).
public enum RoutineLimits {
    public static let targetSets: ClosedRange<Int> = 1...10
    public static let defaultTargetSets = 3
    public static let targetReps: ClosedRange<Int> = 1...100
    /// `0` = dinlenme yok.
    public static let restSec: ClosedRange<Int> = 0...600
    public static let nameMaxLength = 50

    /// Aralıklara sıkıştırılmış kopya; DURATION egzersizinde targetReps nil.
    ///
    /// Boş (`nil`) `targetReps` ve `restSec` boş kalır.
    public static func coerced(_ exercise: RoutineExercise) -> RoutineExercise {
        var result = exercise
        result.targetSets = exercise.targetSets.clamped(to: targetSets)
        result.targetReps =
            exercise.exercise.type == .duration ? nil : exercise.targetReps?.clamped(to: targetReps)
        result.restSec = exercise.restSec?.clamped(to: restSec)
        return result
    }
}

extension Comparable {
    fileprivate func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
