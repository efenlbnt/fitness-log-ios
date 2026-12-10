import Domain
import Foundation

/// Tahmini 1RM rekoru kıran bir antrenmanın kutlaması (spec §8); rozetler kırılan tüm rekorları listeler.
struct RecordCelebration: Equatable, Identifiable {
    /// Bitirilen antrenmanın id'si.
    let id: Int64
    /// Kırılan her rekor, `DetectNewRecords`'un sırasıyla.
    let badges: [RecordBadgeUi]

    /// `workoutId`'li antrenmanın `records`'u için; aralarında `.estimatedOneRepMax` yoksa `nil` (kutlama yok).
    /// Egzersiz adları `locale`'e göre çözülür.
    init?(workoutId: Int64, records: [NewRecord], locale: Locale) {
        guard records.contains(where: { $0.type == .estimatedOneRepMax }) else { return nil }
        id = workoutId
        badges = records.enumerated().map { index, record in
            RecordBadgeUi(
                id: index,
                exerciseName: record.exercise.displayName(for: locale),
                type: record.type,
                valueKg: record.valueKg,
                previousKg: record.previousKg
            )
        }
    }
}

/// Kırılan bir rekorun rozeti; değerler kg.
struct RecordBadgeUi: Equatable, Identifiable {
    /// Kutlama içindeki sıra.
    let id: Int
    /// Uygulama diline göre çözülmüş egzersiz adı.
    let exerciseName: String
    let type: RecordType
    let valueKg: Double
    let previousKg: Double
}
