import Foundation
import GRDB

/// Veritabanı şemasının (migration'ların) ve veritabanı fabrikalarının tek kaynağı.
///
/// Şema değişikliği her zaman **yeni** isimli migration ile yapılır; kaydedilmiş migration'lar düzenlenmez.
public enum AppDatabase {
    public static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1", migrate: createV1Tables)
        // Hazır egzersizler (spec §4): migration'lar oluşturma anında bir kez ve tek transaction'da koşar,
        // bu yüzden ikinci açılışta tekrar eklenmez.
        migrator.registerMigration("v2", migrate: ExerciseSeed.insert)
        // Geçmiş ekranının tarih aralığı ve sıralama sorguları `started_at` üzerinden (spec §7).
        migrator.registerMigration("v3") { db in
            try db.create(indexOn: "workout", columns: ["started_at"])
        }
        // Sağlık senkron kuyruğu (spec §9). `workout`'a yabancı anahtar bilerek yok: silinen antrenmanın satırı
        // kalır ki sağlık kaydı da silinsin.
        migrator.registerMigration("v4") { db in
            try db.create(table: "health_sync_queue") { table in
                table.primaryKey("workout_id", .integer)
                table.column("version", .integer).notNull()
            }
        }
        return migrator
    }

    /// Application Support altındaki `fitness-log.sqlite` dosyasını açar (dizini gerekirse oluşturur) ve
    /// migration'ları koşar. Dosya iCloud/bilgisayar yedeğine dahildir (kullanıcı kararı).
    public static func makeDefault() throws -> any DatabaseWriter {
        let directory = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return try make(at: directory.appendingPathComponent("fitness-log.sqlite"))
    }

    /// `url`'deki veritabanı dosyasını açar (yoksa oluşturur) ve migration'ları koşar.
    static func make(at url: URL) throws -> any DatabaseWriter {
        let pool = try DatabasePool(path: url.path)
        try migrator.migrate(pool)
        return pool
    }

    /// Testler ve UI testleri için migration'ları koşulmuş (hazır egzersizler yüklü) bellek içi veritabanı.
    public static func makeInMemory() throws -> any DatabaseWriter {
        let queue = try DatabaseQueue()
        try migrator.migrate(queue)
        return queue
    }

    // Zamanlar epoch milisaniye INTEGER, enum'lar rawValue TEXT, bool'lar INTEGER (spec §3).
    private static func createV1Tables(_ db: Database) throws {
        try db.create(table: "exercise") { table in
            table.autoIncrementedPrimaryKey("id")
            // Kolon düzeyi NOCASE: ORDER BY ve `=` karşılaştırmaları (ör. aynı ad kontrolü) büyük/küçük harf duyarsız.
            table.column("name", .text).notNull().collate(.nocase)
            table.column("name_tr", .text)
            table.column("muscle_group", .text).notNull()
            table.column("equipment", .text).notNull()
            table.column("type", .text).notNull()
            table.column("is_custom", .boolean).notNull()
            table.column("is_archived", .boolean).notNull()
        }
        try db.create(table: "workout") { table in
            table.autoIncrementedPrimaryKey("id")
            table.column("started_at", .integer).notNull()
            table.column("finished_at", .integer)
            table.column("name", .text)
            table.column("note", .text)
        }
        try db.create(table: "workout_exercise") { table in
            table.autoIncrementedPrimaryKey("id")
            table.column("workout_id", .integer).notNull().indexed().references("workout", onDelete: .cascade)
            table.column("exercise_id", .integer).notNull().indexed().references("exercise", onDelete: .restrict)
            table.column("position", .integer).notNull()
            table.column("target_reps", .integer)
            table.column("rest_sec", .integer)
        }
        try db.create(table: "workout_set") { table in
            table.autoIncrementedPrimaryKey("id")
            table.column("workout_exercise_id", .integer).notNull().indexed()
                .references("workout_exercise", onDelete: .cascade)
            table.column("position", .integer).notNull()
            table.column("weight_kg", .double)
            table.column("reps", .integer)
            table.column("duration_sec", .integer)
            table.column("rpe", .double)
            table.column("completed", .boolean).notNull()
        }
        try db.create(table: "routine") { table in
            table.autoIncrementedPrimaryKey("id")
            table.column("name", .text).notNull().collate(.nocase)
        }
        try db.create(table: "routine_exercise") { table in
            table.autoIncrementedPrimaryKey("id")
            table.column("routine_id", .integer).notNull().indexed().references("routine", onDelete: .cascade)
            table.column("exercise_id", .integer).notNull().indexed().references("exercise", onDelete: .restrict)
            table.column("position", .integer).notNull()
            table.column("target_sets", .integer).notNull()
            table.column("target_reps", .integer)
            table.column("rest_sec", .integer)
        }
    }
}
