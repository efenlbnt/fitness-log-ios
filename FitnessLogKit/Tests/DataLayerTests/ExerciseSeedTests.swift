import Domain
import Foundation
import GRDB
import Testing

@testable import DataLayer

/// Hazır egzersiz kütüphanesinin (`v2` migration'ı) yüklenmesi.
struct ExerciseSeedTests {
    @Test func newDatabaseContainsBuiltInExercises() async throws {
        let repository = GRDBExerciseRepository(writer: try AppDatabase.makeInMemory())

        // Gözlem, saklanan enum değerleri çözülemezse hata fırlatır.
        let exercises = try await currentValue(repository.observeExercises())

        #expect(exercises.count == 64)
        #expect(exercises.allSatisfy { !$0.isCustom && !$0.isArchived && $0.nameTr != nil })
    }

    @Test func reopeningDatabaseFileDoesNotInsertExercisesAgain() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("fitness-log.sqlite")

        #expect(try exerciseCount(try AppDatabase.make(at: url)) == 64)
        #expect(try exerciseCount(try AppDatabase.make(at: url)) == 64)
    }

    private func exerciseCount(_ writer: any DatabaseWriter) throws -> Int {
        try writer.read { db in try ExerciseRecord.fetchCount(db) }
    }
}
