import Foundation

/// Bir antrenmanın kırdığı rekorlar, bitirme sonrası kutlama için (spec §8). Tüm bitmiş antrenmanlarla bellekte
/// karşılaştırır (kişisel ölçekte ucuz).
public struct DetectNewRecords: Sendable {
    private let repository: any WorkoutRepository

    public init(repository: any WorkoutRepository) {
        self.repository = repository
    }

    /// `workoutId`'li antrenmanın, ondan önce başlamış bitmiş antrenmanlara göre kırdığı rekorlar, tüm
    /// `RecordType`'lar (kurallar ve sıra: `NewRecord.detect(in:comparedWith:)`). `FinishWorkout` `.finished`
    /// döndükten sonra çağrılır. Kutlama yalnızca `.estimatedOneRepMax` türü varsa gösterilir; rozetler hepsini
    /// listeler. Hiçbir rekor kırılmadıysa veya antrenman yoksa boş.
    public func callAsFunction(workoutId: Int64) async throws -> [NewRecord] {
        let observed = try await firstValue(of: repository.observeWorkout(id: workoutId))
        guard case .some(.some(let workout)) = observed else { return [] }
        let finished = try await firstValue(of: repository.observeFinishedWorkouts()) ?? []
        return NewRecord.detect(in: workout, comparedWith: finished)
    }

    private func firstValue<Element>(of sequence: any AsyncSequence<Element, any Error>) async throws -> Element? {
        for try await value in sequence {
            return value
        }
        return nil
    }
}
