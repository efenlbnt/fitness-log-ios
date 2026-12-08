import GRDB
import Testing

@testable import DataLayer

struct AppDatabaseTests {
    @Test func migratorRunsOnInMemoryDatabase() throws {
        let dbQueue = try DatabaseQueue()

        try AppDatabase.migrator.migrate(dbQueue)

        let hasCompleted = try dbQueue.read { db in
            try AppDatabase.migrator.hasCompletedMigrations(db)
        }
        #expect(hasCompleted)
    }
}
