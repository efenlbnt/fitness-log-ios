import Foundation

/// Bir antrenmanı yalnızca tamamlanmış setleriyle şimdi bitirir.
///
/// Kayıtlı durumu kullanır: bekleyen düzenlemeler önce kaydedilmelidir. Dinlenme sayacını durdurmak çağıranın
/// işidir.
public struct FinishWorkout: Sendable {
    private let repository: any WorkoutRepository
    private let clock: AppClock

    public init(repository: any WorkoutRepository, clock: AppClock) {
        self.repository = repository
        self.clock = clock
    }

    /// Kurallar ve atomiklik: `WorkoutRepository.finishWorkoutKeepingCompletedSets(id:finishedAt:)`.
    public func callAsFunction(workoutId: Int64) async throws -> FinishWorkoutResult {
        try await repository.finishWorkoutKeepingCompletedSets(id: workoutId, finishedAt: clock.now())
    }
}
