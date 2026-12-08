import GRDB

/// Veritabanı migration'larının tek kaynağı. Tablolar Adım 02'de eklenir.
public enum AppDatabase {
    public static var migrator: DatabaseMigrator {
        DatabaseMigrator()
    }
}
