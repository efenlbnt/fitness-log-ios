import Foundation

/// O gün (bitmiş veya devam eden) bir antrenman başlatıldı mı; hatırlatıcıyı atlamak için (spec §10).
public struct HasWorkoutOnDate: Sendable {
    private let workoutRepository: any WorkoutRepository

    public init(workoutRepository: any WorkoutRepository) {
        self.workoutRepository = workoutRepository
    }

    /// Takvim `date`'in gün aralığını hesaplayamadı.
    public struct DayIntervalUnavailable: Error {
        public let calendar: Calendar.Identifier
    }

    /// Bir antrenmanın `startedAt`'i `date`'in `calendar`'daki gününe ([gün başı, sonraki gün başı)) düşüyorsa `true`.
    ///
    /// - Throws: Takvim günün aralığını hesaplayamazsa `DayIntervalUnavailable`; depo hataları olduğu gibi.
    public func callAsFunction(_ date: Date, calendar: Calendar) async throws -> Bool {
        guard let day = calendar.dateInterval(of: .day, for: date) else {
            throw DayIntervalUnavailable(calendar: calendar.identifier)
        }
        for try await active in workoutRepository.observeActiveWorkout() {
            if let startedAt = active?.startedAt, day.start <= startedAt, startedAt < day.end { return true }
            break
        }
        for try await finished in workoutRepository.observeFinishedWorkouts(in: day) {
            return !finished.isEmpty
        }
        return false
    }
}
