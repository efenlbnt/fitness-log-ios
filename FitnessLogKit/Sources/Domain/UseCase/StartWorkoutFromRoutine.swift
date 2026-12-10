import Foundation

/// Devam eden antrenman varsa onun id'si (rutin uygulanmaz, Android ile aynı); yoksa
/// `createWorkoutFromRoutine` ile `clock.now()` anında yeni antrenman. Rutin yoksa `nil`.
///
/// Devam eden antrenman kontrolü ile oluşturma ayrı transaction'lardadır; tek çağıran başlat ViewModel'idir
/// (`isStarting` ile ikinci başlatma engellenir) — `StartWorkout` ile aynı kabul.
public struct StartWorkoutFromRoutine: Sendable {
    private let repository: any WorkoutRepository
    private let clock: AppClock

    public init(repository: any WorkoutRepository, clock: AppClock) {
        self.repository = repository
        self.clock = clock
    }

    /// Kopyalama kuralları ve atomiklik: `WorkoutRepository.createWorkoutFromRoutine(routineId:startedAt:)`.
    public func callAsFunction(routineId: Int64) async throws -> Int64? {
        for try await active in repository.observeActiveWorkout() {
            if let active { return active.id }
            break
        }
        return try await repository.createWorkoutFromRoutine(routineId: routineId, startedAt: clock.now())
    }
}
