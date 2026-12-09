import Foundation

/// Devam eden antrenman yoksa şimdi yeni bir boş antrenman başlatır (tek aktif antrenman vardır).
public struct StartWorkout: Sendable {
    private let repository: any WorkoutRepository
    private let clock: AppClock

    public init(repository: any WorkoutRepository, clock: AppClock) {
        self.repository = repository
        self.clock = clock
    }

    /// Devam eden antrenmanın id'sini döndürür: varsa mevcut olanın, yoksa yeni oluşturulanın.
    public func callAsFunction() async throws -> Int64 {
        for try await active in repository.observeActiveWorkout() {
            if let active { return active.id }
            break
        }
        return try await repository.createWorkout(startedAt: clock.now(), name: nil)
    }
}
