import Foundation

/// Devam eden antrenmanı egzersizlerinin "Önceki" ipuçlarıyla birlikte yayar; devam eden antrenman yoksa `nil`.
public struct ObserveActiveWorkout: Sendable {
    private let repository: any WorkoutRepository

    public init(repository: any WorkoutRepository) {
        self.repository = repository
    }

    /// Abone olunca güncel değeri, sonra her değişiklikte yenisini yayar; değişmeyen değer tekrar yayılmaz.
    ///
    /// Önceki setlere yalnızca antrenmandaki egzersiz kümesi değişince yeniden abone olunur. Küme değişince yeni
    /// küme için önceki setler gelene kadar yayın bekler (yeni egzersiz ipuçsuz görünüp sonra dolmaz). Kaynaklardan
    /// biri hata verirse dizi o hatayla biter.
    public func callAsFunction() -> any AsyncSequence<ActiveWorkout?, any Error> & Sendable {
        let repository = self.repository
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await Self.run(repository: repository) { continuation.yield($0) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private enum Event: Sendable {
        case workout(Workout?)
        case previousSets(exerciseIds: Set<Int64>, [Int64: [WorkoutSet]])
    }

    /// İki kaynağı tek olay dizisinde birleştirir; durum yalnızca bu döngüde tutulur.
    private static func run(
        repository: any WorkoutRepository,
        yield: (ActiveWorkout?) -> Void
    ) async throws {
        let (events, sink) = AsyncThrowingStream<Event, any Error>.makeStream()
        let workoutTask = Task {
            await forward(repository.observeActiveWorkout(), to: sink, finishOnEnd: true) { .workout($0) }
        }
        var previousTask: Task<Void, Never>?
        defer {
            workoutTask.cancel()
            previousTask?.cancel()
        }

        var workout: Workout??  // dış nil: henüz gelmedi
        var exerciseIds: Set<Int64>?
        var previousSets: [Int64: [WorkoutSet]]?  // `exerciseIds` için; nil: henüz gelmedi
        var lastEmitted: ActiveWorkout??

        for try await event in events {
            switch event {
            case .workout(let active):
                workout = .some(active)
                let ids = Set(active?.exercises.map(\.exercise.id) ?? [])
                if ids != exerciseIds {
                    exerciseIds = ids
                    previousTask?.cancel()
                    previousTask = nil
                    if ids.isEmpty {
                        previousSets = [:]
                    } else {
                        previousSets = nil
                        previousTask = Task {
                            await forward(
                                repository.observePreviousSets(exerciseIds: ids), to: sink, finishOnEnd: false
                            ) { .previousSets(exerciseIds: ids, $0) }
                        }
                    }
                }
            case .previousSets(let ids, let sets):
                guard ids == exerciseIds else { continue }  // eski kümeden kalan değer
                previousSets = sets
            }

            guard let workout else { continue }
            let value: ActiveWorkout?
            if let active = workout {
                guard let previousSets else { continue }
                value = ActiveWorkout(workout: active, previousSets: previousSets)
            } else {
                value = nil
            }
            if lastEmitted != .some(value) {
                lastEmitted = .some(value)
                yield(value)
            }
        }
    }

    /// `source`'un değerlerini `transform` ile `sink`'e aktarır. Hata `sink`'i bitirir; normal bitişte
    /// `finishOnEnd` ise `sink` de biter. İptalde sessizce çıkar.
    private static func forward<Element>(
        _ source: any AsyncSequence<Element, any Error>,
        to sink: AsyncThrowingStream<Event, any Error>.Continuation,
        finishOnEnd: Bool,
        transform: (Element) -> Event
    ) async {
        do {
            for try await element in source {
                sink.yield(transform(element))
            }
            if finishOnEnd { sink.finish() }
        } catch {
            if !Task.isCancelled { sink.finish(throwing: error) }
        }
    }
}
