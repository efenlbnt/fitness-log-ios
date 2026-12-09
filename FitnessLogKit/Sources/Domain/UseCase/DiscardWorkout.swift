import Foundation

/// Bir antrenmanı egzersizleri ve setleriyle birlikte siler. Dinlenme sayacını durdurmak çağıranın işidir.
public struct DiscardWorkout: Sendable {
    private let repository: any WorkoutRepository

    public init(repository: any WorkoutRepository) {
        self.repository = repository
    }

    /// Antrenman yoksa no-op.
    public func callAsFunction(workoutId: Int64) async throws {
        try await repository.deleteWorkout(id: workoutId)
    }
}
