import Foundation

/// Bir antrenman şablonu, ör. "Push Day".
public struct Routine: Sendable, Hashable {
    /// Kaydedilene kadar `0`.
    public var id: Int64
    public var name: String
    /// `position` artan sıralı.
    public var exercises: [RoutineExercise]

    public init(id: Int64 = 0, name: String, exercises: [RoutineExercise] = []) {
        self.id = id
        self.name = name
        self.exercises = exercises
    }
}
