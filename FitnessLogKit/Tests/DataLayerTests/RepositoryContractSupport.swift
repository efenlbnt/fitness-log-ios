import DataLayer
import Domain
import Foundation
import GRDB
import TestSupport
import Testing

/// Sözleşme testlerinin koştuğu repository seti: aynı testler hem fake hem GRDB implementasyonuna karşı koşar.
enum RepositoryKind: CaseIterable, Sendable {
    case fake
    case grdb
}

struct Repositories {
    let exercises: any ExerciseRepository
    let workouts: any WorkoutRepository
    let routines: any RoutineRepository
    /// Antrenman deposunun kuyruğa eklemesini okumak için; anahtar testleri ayrı (`GRDBHealthSyncRepositoryTests`).
    let healthSync: any HealthSyncRepository
}

/// Boş bir veritabanı (fake'te paylaşılan `InMemoryStore`, GRDB'de bellek içi veritabanı) üzerinde repository seti.
/// Sağlık senkron kuyruğu version'ları `clock` ile hesaplanır.
func makeRepositories(_ kind: RepositoryKind, clock: AppClock = .fixed(TestDates.late)) throws -> Repositories {
    switch kind {
    case .fake:
        let store = InMemoryStore()
        return Repositories(
            exercises: FakeExerciseRepository(store: store),
            workouts: FakeWorkoutRepository(store: store, clock: clock),
            routines: FakeRoutineRepository(store: store),
            healthSync: FakeHealthSyncRepository(store: store, clock: clock)
        )
    case .grdb:
        let writer = try makeEmptyGRDBDatabase()
        return Repositories(
            exercises: GRDBExerciseRepository(writer: writer),
            workouts: GRDBWorkoutRepository(writer: writer, clock: clock),
            routines: GRDBRoutineRepository(writer: writer),
            // Anahtar bu testlerde yazılmaz; `.standard`'a dokunulmaz.
            healthSync: GRDBHealthSyncRepository(writer: writer, defaults: .standard, clock: clock)
        )
    }
}

/// Hazır egzersizleri (seed) silinmiş bellek içi GRDB veritabanı; sözleşme testleri boş veritabanıyla başlar.
func makeEmptyGRDBDatabase() throws -> any DatabaseWriter {
    let writer = try AppDatabase.makeInMemory()
    try writer.write { db in try db.execute(sql: "DELETE FROM exercise") }
    return writer
}

/// Sabit test zamanları (tam saniye; GRDB'nin milisaniye saklamasında kayıpsız).
enum TestDates {
    static let early = Date(timeIntervalSince1970: 1_700_000_000)
    static let middle = Date(timeIntervalSince1970: 1_700_003_600)
    static let late = Date(timeIntervalSince1970: 1_700_007_200)
}

func makeExercise(_ name: String, isArchived: Bool = false) -> Exercise {
    Exercise(
        name: name,
        muscleGroup: .chest,
        equipment: .barbell,
        type: .weightReps,
        isCustom: true,
        isArchived: isArchived
    )
}

/// Egzersizi ekler ve id'si dolu halini döndürür.
func insertExercise(_ name: String, into repository: any ExerciseRepository) async throws -> Exercise {
    var exercise = makeExercise(name)
    exercise.id = try await repository.addExercise(exercise)
    return exercise
}

// MARK: - Gözlem yardımcıları

struct ObservationTimeoutError: Error, CustomStringConvertible {
    let lastValue: String

    var description: String { "Beklenen değer zaman aşımında gelmedi; son değer: \(lastValue)" }
}

/// Gözlem dizisini, toplam `timeout` süresi dolunca `ObservationTimeoutError` ile biten bir akışa çevirir.
/// Akış sonlanınca (iterator bırakılınca) gözlem iptal edilir.
func observe<Value: Sendable>(
    _ sequence: any AsyncSequence<Value, any Error> & Sendable,
    timeout: Duration = .seconds(5)
) -> AsyncThrowingStream<Value, any Error> {
    let (stream, continuation) = AsyncThrowingStream<Value, any Error>.makeStream()
    let pump = Task {
        do {
            for try await value in sequence {
                continuation.yield(value)
            }
            continuation.finish()
        } catch {
            continuation.finish(throwing: error)
        }
    }
    let timer = Task {
        try? await Task.sleep(for: timeout)
        continuation.finish(throwing: ObservationTimeoutError(lastValue: "-"))
    }
    continuation.onTermination = { _ in
        pump.cancel()
        timer.cancel()
    }
    return stream
}

extension AsyncThrowingStream.Iterator {
    /// `predicate`'i sağlayan değer gelene kadar okur (ara değerleri atlar).
    mutating func next(where predicate: (Element) -> Bool) async throws -> Element {
        var last: Element?
        do {
            while let value = try await next() {
                if predicate(value) { return value }
                last = value
            }
        } catch is ObservationTimeoutError {
            throw ObservationTimeoutError(lastValue: last.map { String(describing: $0) } ?? "yok")
        }
        throw ObservationTimeoutError(lastValue: "akış bitti")
    }
}

/// Gözleme abone olunca hemen gelen (güncel) değer.
func currentValue<Value: Sendable>(_ sequence: any AsyncSequence<Value, any Error> & Sendable) async throws -> Value {
    var iterator = observe(sequence).makeAsyncIterator()
    return try await iterator.next { _ in true }
}
