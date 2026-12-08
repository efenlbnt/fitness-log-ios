import Domain
import Foundation
import Synchronization

/// Fake repository'lerin paylaştığı bellek içi veritabanı. Fake'ler gerçek (GRDB) implementasyonla aynı
/// sözleşmeyi izler; sözleşme Domain'deki repository protokollerinin doc-comment'lerinde yazılıdır.
///
/// Antrenman ve rutin fake'leri egzersizleri buradan çözümler ve `exerciseId` doğrular; bu yüzden birlikte
/// kullanılan fake'ler aynı örneği almalıdır. Her yazma tek "transaction"dır: hata fırlatırsa hiçbir şey yazılmaz.
/// Id'ler her tabloda 1'den artar.
public final class InMemoryStore: Sendable {
    private struct State {
        var tables = Tables()
        var observers: [Int: (Tables) -> Void] = [:]
        var nextObserverId = 0
    }

    private let state = Mutex(State())

    public init() {}

    /// Abone olunca `query`'nin güncel sonucunu, sonra her yazmada değişen sonucu yayar. Abonelik sonlanınca
    /// gözlemci kaldırılır.
    func observe<Value: Equatable & Sendable>(
        _ query: @escaping @Sendable (Tables) -> Value
    ) -> AsyncThrowingStream<Value, any Error> {
        let (stream, continuation) = AsyncThrowingStream<Value, any Error>.makeStream()
        let id = state.withLock { state in
            let id = state.nextObserverId
            state.nextObserverId += 1
            var last: Value?
            let notify: (Tables) -> Void = { tables in
                let value = query(tables)
                guard value != last else { return }
                last = value
                continuation.yield(value)
            }
            notify(state.tables)
            state.observers[id] = notify
            return id
        }
        continuation.onTermination = { [weak self] _ in
            self?.state.withLock { _ = $0.observers.removeValue(forKey: id) }
        }
        return stream
    }

    /// `body`'yi tablaların bir kopyasında çalıştırır; hata fırlatmazsa kopyayı yazar ve gözlemcileri uyarır.
    func write<T: Sendable>(_ body: (inout Tables) throws -> T) throws -> T {
        try state.withLock { state in
            var tables = state.tables
            let result = try body(&tables)
            state.tables = tables
            for notify in state.observers.values {
                notify(tables)
            }
            return result
        }
    }
}

/// Fake'lerin bulunamayan ebeveyn veya egzersiz için fırlattığı hata (sözleşme hata tipini belirtmez).
struct NotFoundError: Error {}

protocol Row: Sendable {
    var id: Int64 { get }
}

extension Exercise: Row {}

/// SQLite'taki bir tablonun karşılığı; id'ler 1'den artar ve silinen id yeniden kullanılmaz.
struct Table<Element: Row>: Sendable {
    private(set) var rows: [Element] = []
    private var lastId: Int64 = 0

    func row(_ id: Int64) -> Element? {
        rows.first { $0.id == id }
    }

    mutating func insert(_ makeRow: (Int64) -> Element) -> Int64 {
        lastId += 1
        rows.append(makeRow(lastId))
        return lastId
    }

    /// `id`'li satırı günceller; yoksa no-op.
    mutating func update(_ id: Int64, _ body: (inout Element) -> Void) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
        body(&rows[index])
    }

    mutating func removeAll(where shouldRemove: (Element) -> Bool) {
        rows.removeAll(where: shouldRemove)
    }
}

struct WorkoutRow: Row {
    var id: Int64
    var startedAt: Date
    var finishedAt: Date?
    var name: String?
    var note: String?
}

struct WorkoutExerciseRow: Row {
    var id: Int64
    var workoutId: Int64
    var exerciseId: Int64
    var position: Int
    var targetReps: Int?
    var restSec: Int?
}

struct SetRow: Row {
    var id: Int64 { workoutSet.id }
    var workoutExerciseId: Int64
    var workoutSet: WorkoutSet
}

struct RoutineRow: Row {
    var id: Int64
    var name: String
}

struct RoutineExerciseRow: Row {
    var id: Int64
    var routineId: Int64
    var exerciseId: Int64
    var position: Int
    var targetSets: Int
    var targetReps: Int?
    var restSec: Int?
}

struct Tables: Sendable {
    var exercises = Table<Exercise>()
    var workouts = Table<WorkoutRow>()
    var workoutExercises = Table<WorkoutExerciseRow>()
    var sets = Table<SetRow>()
    var routines = Table<RoutineRow>()
    var routineExercises = Table<RoutineExerciseRow>()
}

extension String {
    /// SQLite `NOCASE` sıralaması: yalnızca ASCII harfler katlanır, sonra UTF-8 bayt sırası.
    func nocasePrecedes(_ other: String, tieBreak: Bool) -> Bool {
        let lhs = utf8.map(Self.foldASCII)
        let rhs = other.utf8.map(Self.foldASCII)
        return lhs == rhs ? tieBreak : lhs.lexicographicallyPrecedes(rhs)
    }

    private static func foldASCII(_ byte: UInt8) -> UInt8 {
        (65...90).contains(byte) ? byte + 32 : byte
    }
}
