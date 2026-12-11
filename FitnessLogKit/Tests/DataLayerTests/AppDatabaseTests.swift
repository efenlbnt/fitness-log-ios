import Domain
import Foundation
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
        #expect(AppDatabase.migrator.migrations == ["v1", "v2", "v3", "v4"])
    }

    @Test func v3AddsStartedAtIndexAndKeepsExistingData() async throws {
        let dbQueue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(dbQueue, upTo: "v2")
        let workoutId = try await dbQueue.write { db -> Int64 in
            let exerciseId = try #require(try Int64.fetchOne(db, sql: "SELECT MIN(id) FROM exercise"))
            try db.execute(
                sql: """
                    INSERT INTO workout (started_at, finished_at, name, note)
                    VALUES (1700000000123, 1700003600456, 'Push', 'Note')
                    """
            )
            let workoutId = db.lastInsertedRowID
            try db.execute(
                sql: """
                    INSERT INTO workout_exercise (workout_id, exercise_id, position, target_reps, rest_sec)
                    VALUES (?, ?, 0, 8, 90)
                    """,
                arguments: [workoutId, exerciseId]
            )
            try db.execute(
                sql: """
                    INSERT INTO workout_set (workout_exercise_id, position, weight_kg, reps, rpe, completed)
                    VALUES (?, 0, 60.5, 5, 8, 1)
                    """,
                arguments: [db.lastInsertedRowID]
            )
            return workoutId
        }
        let repository = GRDBWorkoutRepository(writer: dbQueue, clock: .system)
        let before = try await currentValue(repository.observeWorkout(id: workoutId))
        #expect(try await dbQueue.read(Self.hasStartedAtIndex) == false)

        try AppDatabase.migrator.migrate(dbQueue)

        #expect(try await dbQueue.read(Self.hasStartedAtIndex))
        let after = try await currentValue(repository.observeWorkout(id: workoutId))
        #expect(after != nil)
        #expect(after == before)
        #expect(after?.startedAt == Date(timeIntervalSince1970: 1_700_000_000.123))
        #expect(after?.note == "Note")
        #expect(after?.exercises.first?.sets.first?.weightKg == 60.5)
    }

    @Test func v4AddsHealthSyncQueueWithoutForeignKeyAndKeepsExistingData() async throws {
        let dbQueue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(dbQueue, upTo: "v3")
        let workoutId = try await dbQueue.write { db -> Int64 in
            try db.execute(
                sql: """
                    INSERT INTO workout (started_at, finished_at, name, note)
                    VALUES (1700000000123, 1700003600456, 'Push', 'Note')
                    """
            )
            return db.lastInsertedRowID
        }
        let repository = GRDBWorkoutRepository(writer: dbQueue, clock: .system)
        let before = try await currentValue(repository.observeWorkout(id: workoutId))
        #expect(try await dbQueue.read { try $0.tableExists("health_sync_queue") } == false)

        try AppDatabase.migrator.migrate(dbQueue)

        let (columns, primaryKey, foreignKeys) = try await dbQueue.read { db in
            (
                try db.columns(in: "health_sync_queue").map { "\($0.name) \($0.type) \($0.isNotNull)" },
                try db.primaryKey("health_sync_queue").columns,
                try db.foreignKeys(on: "health_sync_queue").count
            )
        }
        #expect(columns == ["workout_id INTEGER false", "version INTEGER true"])
        #expect(primaryKey == ["workout_id"])
        #expect(foreignKeys == 0)
        // Yabancı anahtar yok: silinmiş (hiç olmayan) antrenmanın satırı yazılabilir.
        try await dbQueue.write { db in
            try db.execute(sql: "INSERT INTO health_sync_queue (workout_id, version) VALUES (999, 1)")
        }
        let after = try await currentValue(repository.observeWorkout(id: workoutId))
        #expect(after != nil)
        #expect(after == before)
    }

    private static func hasStartedAtIndex(_ db: Database) throws -> Bool {
        try db.indexes(on: "workout").contains { $0.columns == ["started_at"] }
    }
}
