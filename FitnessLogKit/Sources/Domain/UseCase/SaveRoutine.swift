import Foundation

/// Adı doğrular (`RoutineName.validated` hatasını fırlatır), egzersizleri `RoutineLimits.coerced` ile aralıklara
/// sıkıştırır, `position`'ları dizi sırasına göre 0..n-1 yazar ve kaydeder.
public struct SaveRoutine: Sendable {
    private let repository: any RoutineRepository

    public init(repository: any RoutineRepository) {
        self.repository = repository
    }

    /// Rutinin id'sini döndürür. Kaydetme kuralları: `RoutineRepository.saveRoutine(_:)`.
    public func callAsFunction(_ routine: Routine) async throws -> Int64 {
        var routine = routine
        routine.name = try RoutineName.validated(routine.name)
        routine.exercises = routine.exercises.enumerated().map { index, exercise in
            var coerced = RoutineLimits.coerced(exercise)
            coerced.position = index
            return coerced
        }
        return try await repository.saveRoutine(routine)
    }
}
