import GRDB

/// Tablo satırlarının GRDB kayıt tipleri. Kolonlar snake_case; Swift özellikleri camelCase ve otomatik eşlenir.
/// `id == nil` henüz eklenmemiş satırdır; eklenince SQLite'ın ürettiği id yazılır.
protocol TableRowRecord: Codable, FetchableRecord, MutablePersistableRecord {
    var id: Int64? { get set }
}

extension TableRowRecord {
    static var databaseColumnDecodingStrategy: DatabaseColumnDecodingStrategy { .convertFromSnakeCase }
    static var databaseColumnEncodingStrategy: DatabaseColumnEncodingStrategy { .convertToSnakeCase }

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct ExerciseRecord: TableRowRecord {
    static let databaseTableName = "exercise"

    var id: Int64?
    var name: String
    var nameTr: String?
    var muscleGroup: String
    var equipment: String
    var type: String
    var isCustom: Bool
    var isArchived: Bool
}

struct WorkoutRecord: TableRowRecord {
    static let databaseTableName = "workout"

    var id: Int64?
    /// Epoch milisaniye.
    var startedAt: Int64
    /// Epoch milisaniye; devam eden antrenmanda `nil`.
    var finishedAt: Int64?
    var name: String?
    var note: String?
}

struct WorkoutExerciseRecord: TableRowRecord {
    static let databaseTableName = "workout_exercise"

    var id: Int64?
    var workoutId: Int64
    var exerciseId: Int64
    var position: Int
    var targetReps: Int?
    var restSec: Int?
}

struct WorkoutSetRecord: TableRowRecord {
    static let databaseTableName = "workout_set"

    var id: Int64?
    var workoutExerciseId: Int64
    var position: Int
    var weightKg: Double?
    var reps: Int?
    var durationSec: Int?
    var rpe: Double?
    var completed: Bool
}

struct RoutineRecord: TableRowRecord {
    static let databaseTableName = "routine"

    var id: Int64?
    var name: String
}

struct RoutineExerciseRecord: TableRowRecord {
    static let databaseTableName = "routine_exercise"

    var id: Int64?
    var routineId: Int64
    var exerciseId: Int64
    var position: Int
    var targetSets: Int
    var targetReps: Int?
    var restSec: Int?
}

/// Sağlık senkron kuyruğunun satırı; birincil anahtar `workout_id` (otomatik id yok).
struct HealthSyncQueueRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "health_sync_queue"
    static var databaseColumnDecodingStrategy: DatabaseColumnDecodingStrategy { .convertFromSnakeCase }
    static var databaseColumnEncodingStrategy: DatabaseColumnEncodingStrategy { .convertToSnakeCase }

    var workoutId: Int64
    var version: Int64
}
