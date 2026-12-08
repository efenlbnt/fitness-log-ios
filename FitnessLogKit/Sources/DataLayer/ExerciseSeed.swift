import Foundation
import GRDB

/// Hazır egzersiz kütüphanesi (spec §4): paketteki `exercises.json`'daki 64 egzersiz.
enum ExerciseSeed {
    /// `exercises.json`'daki bir kayıt; enum alanları saklandığı gibi (`rawValue`) metindir.
    private struct Entry: Decodable {
        let name: String
        let nameTr: String
        let muscleGroup: String
        let equipment: String
        let type: String
    }

    /// Hazır egzersizleri özel değil ve arşivsiz olarak ekler. Dosya okunamaz veya çözülemezse hata fırlatır.
    static func insert(_ db: Database) throws {
        guard let url = Bundle.module.url(forResource: "exercises", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let entries = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: url))
        for entry in entries {
            var record = ExerciseRecord(
                id: nil,
                name: entry.name,
                nameTr: entry.nameTr,
                muscleGroup: entry.muscleGroup,
                equipment: entry.equipment,
                type: entry.type,
                isCustom: false,
                isArchived: false
            )
            try record.insert(db)
        }
    }
}
