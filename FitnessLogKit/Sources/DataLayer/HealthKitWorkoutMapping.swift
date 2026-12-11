#if canImport(HealthKit)
    import Domain
    import Foundation
    import HealthKit

    /// Bitmiş antrenmanın `HKWorkout` eşlemesi (spec §9); HealthKit deposundan bağımsız, saf ve test edilebilir.
    enum HealthKitWorkoutMapping {
        /// Uygulamaya özel metadata anahtarları (`HK` önekli olamaz).
        static let nameKey = "com.efenlbnt.fitnesslog.name"
        static let noteKey = "com.efenlbnt.fitnesslog.note"

        /// Antrenman başına tek sağlık kaydının kimliği.
        static func syncIdentifier(workoutId: Int64) -> String {
            "workout-\(workoutId)"
        }

        /// Kaydın bitişi. HealthKit bitişin başlangıçtan sonra olmasını ister; `finishedAt <= startedAt` (ör. saat
        /// değişikliğinden sonra) ise `startedAt + 1 sn` yazılır — hep başarısız olan yazma kuyrukta sonsuza dek
        /// kalırdı.
        static func endDate(startedAt: Date, finishedAt: Date) -> Date {
            finishedAt > startedAt ? finishedAt : startedAt.addingTimeInterval(1)
        }

        /// Kaydın metadata'sı. Boş (veya yalnızca boşluk) ad ve not yazılmaz.
        static func metadata(for workout: Workout, version: Int64, timeZone: TimeZone) -> [String: Any] {
            var metadata: [String: Any] = [
                HKMetadataKeySyncIdentifier: syncIdentifier(workoutId: workout.id),
                HKMetadataKeySyncVersion: NSNumber(value: version),
                HKMetadataKeyWasUserEntered: NSNumber(value: true),
                HKMetadataKeyTimeZone: timeZone.identifier,
            ]
            if let name = nonBlank(workout.name) {
                metadata[nameKey] = name
            }
            if let note = nonBlank(workout.note) {
                metadata[noteKey] = note
            }
            return metadata
        }

        private static func nonBlank(_ text: String?) -> String? {
            guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            return text
        }
    }
#endif
