import Foundation

/// Tüm bitmiş antrenmanların CSV'sini üretir (spec §10; biçim: `WorkoutCsv.make`). Egzersiz adları antrenmanla gelen
/// egzersizlerden okunur (arşivlenmişler dahil), ayrı bir egzersiz sorgusu gerekmez. Dosyaya kaydetmek UI'ın işidir.
public struct ExportWorkoutsCsv: Sendable {
    private let repository: any WorkoutRepository

    public init(repository: any WorkoutRepository) {
        self.repository = repository
    }

    /// Tarih/saatler `timeZone`'da, egzersiz adları `locale` dilinde. Ana aktörde çalışmaz (`@concurrent`).
    @concurrent
    public func callAsFunction(timeZone: TimeZone, locale: Locale) async throws -> WorkoutCsvExport {
        var workouts: [Workout] = []
        for try await finished in repository.observeFinishedWorkouts() {
            workouts = finished
            break
        }
        return WorkoutCsv.make(workouts, timeZone: timeZone, locale: locale)
    }
}
