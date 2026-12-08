import GRDB
import Testing

@testable import DataLayer

struct AppDatabaseTests {
    @Test func migratorRunsOnInMemoryDatabase() throws {
        let dbQueue = try DatabaseQueue()

        try AppDatabase.migrator.migrate(dbQueue)

        let (hasCompleted, tables) = try dbQueue.read { db in
            let tables = try ["exercise", "workout", "workout_exercise", "workout_set", "routine", "routine_exercise"]
                .filter { try db.tableExists($0) }
            return (try AppDatabase.migrator.hasCompletedMigrations(db), tables.count)
        }
        #expect(hasCompleted)
        #expect(tables == 6)
    }

    @Test func migrationsAreNamedAndOrdered() {
        #expect(AppDatabase.migrator.migrations == ["v1", "v2"])
    }
}
