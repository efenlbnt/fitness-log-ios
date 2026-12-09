import Foundation

/// Egzersizleri, her biri tek boş setle, bir antrenmanın sonuna ekler.
public struct AddExercisesToWorkout: Sendable {
    private let repository: any WorkoutRepository

    public init(repository: any WorkoutRepository) {
        self.repository = repository
    }

    /// `exerciseIds`'i verilen sırayla `workoutId`'li antrenmanın sonuna tek transaction'da ekler (`targetReps` ve
    /// `restSec` `nil`). Aynı egzersiz birden fazla kez geçebilir; her geçiş ayrı bir antrenman egzersizi olur.
    public func callAsFunction(workoutId: Int64, exerciseIds: [Int64]) async throws {
        try await repository.addExercises(workoutId: workoutId, exerciseIds: exerciseIds)
    }
}
