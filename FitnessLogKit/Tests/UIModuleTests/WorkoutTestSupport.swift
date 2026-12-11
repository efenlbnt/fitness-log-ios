import Domain
import Foundation
import Synchronization
import TestSupport

/// Bir gözlem dizisinin yaydığı her değeri sırasıyla toplar; `eventually` ile beklenir. Bitince `cancel()`.
@MainActor
final class Recorder<Element: Sendable> {
    private(set) var values: [Element] = []
    private var task: Task<Void, Never>?

    init(_ sequence: any AsyncSequence<Element, any Error> & Sendable) {
        task = Task {
            do {
                for try await value in sequence {
                    values.append(value)
                }
            } catch {
                // Testler yalnızca yayılan değerlere bakar.
            }
        }
    }

    var last: Element? { values.last }

    func cancel() {
        task?.cancel()
    }
}

/// Kütüphaneye `type` tipli bir egzersiz ekler ve id'sini döndürür.
func addLibraryExercise(
    _ name: String, type: ExerciseType = .weightReps, to repository: FakeExerciseRepository
) async throws -> Int64 {
    try await repository.addExercise(
        Exercise(name: name, muscleGroup: .fullBody, equipment: .barbell, type: type, isCustom: false))
}

/// `startedAt`'te başlamış, bir saat sonra bitmiş, `exerciseId`'yi `sets` ile içeren antrenman; id'si.
@discardableResult
func addFinishedWorkout(
    startedAt: Date, exerciseId: Int64, sets: [WorkoutSet], to repository: any WorkoutRepository
) async throws -> Int64 {
    let workoutId = try await repository.createWorkout(startedAt: startedAt, name: nil)
    let workoutExerciseId = try await repository.addExercise(
        workoutId: workoutId, exerciseId: exerciseId, targetReps: nil, restSec: nil)
    for set in sets {
        _ = try await repository.addSet(workoutExerciseId: workoutExerciseId, set: set)
    }
    try await repository.finishWorkout(id: workoutId, finishedAt: startedAt.addingTimeInterval(3_600))
    return workoutId
}

/// Tamamlanmış set (`position` repository'de belirlenir).
func completedSet(weightKg: Double? = nil, reps: Int? = nil, durationSec: Int? = nil) -> WorkoutSet {
    WorkoutSet(position: 0, weightKg: weightKg, reps: reps, durationSec: durationSec, completed: true)
}

/// Fake'e delege eden, istenince yazmaları başarısız kılan ve bitirmeden hemen önce `beforeFinish`'i çalıştıran
/// (bitir/iptal yarışını belirlenimli kurmak için) `WorkoutRepository`.
final class StubWorkoutRepository: WorkoutRepository {
    struct WriteError: Error {}
    struct ReadError: Error {}

    let base: FakeWorkoutRepository
    private let failsWrites = Mutex(false)
    private let failsFinishedWorkoutsRead = Mutex(false)
    private let failsWorkoutRead = Mutex(false)
    private let beforeFinish: (@Sendable (FakeWorkoutRepository, Int64) async throws -> Void)?
    private let activeWorkout: (any AsyncSequence<Workout?, any Error> & Sendable)?
    private let finishedInInterval: (any AsyncSequence<[Workout], any Error> & Sendable)?
    private let beforeDelete: (@Sendable () async -> Void)?

    /// `activeWorkout` verilirse `observeActiveWorkout` onu döndürür (okuma hatası testleri için; tek tüketici).
    /// `finishedInInterval` verilirse `observeFinishedWorkouts(in:)` onu döndürür (tek tüketici). `beforeDelete`
    /// `deleteWorkout`'tan hemen önce beklenir (silme sürerken ekrandan ayrılma testleri için).
    init(
        base: FakeWorkoutRepository,
        activeWorkout: (any AsyncSequence<Workout?, any Error> & Sendable)? = nil,
        finishedInInterval: (any AsyncSequence<[Workout], any Error> & Sendable)? = nil,
        beforeFinish: (@Sendable (FakeWorkoutRepository, Int64) async throws -> Void)? = nil,
        beforeDelete: (@Sendable () async -> Void)? = nil
    ) {
        self.base = base
        self.activeWorkout = activeWorkout
        self.finishedInInterval = finishedInInterval
        self.beforeFinish = beforeFinish
        self.beforeDelete = beforeDelete
    }

    /// Bundan sonraki yazmalar `WriteError` fırlatsın mı.
    func setFailsWrites(_ fails: Bool) {
        failsWrites.withLock { $0 = fails }
    }

    /// Bundan sonraki `observeFinishedWorkouts()` okumaları `ReadError` fırlatsın mı (rekor tespiti hatası için).
    func setFailsFinishedWorkoutsRead(_ fails: Bool) {
        failsFinishedWorkoutsRead.withLock { $0 = fails }
    }

    /// Bundan sonraki `observeWorkout(id:)` okumaları `ReadError` fırlatsın mı (detay okuma hatası için).
    func setFailsWorkoutRead(_ fails: Bool) {
        failsWorkoutRead.withLock { $0 = fails }
    }

    private func checkWrite() throws {
        if failsWrites.withLock({ $0 }) { throw WriteError() }
    }

    func observeActiveWorkout() -> any AsyncSequence<Workout?, any Error> & Sendable {
        activeWorkout ?? base.observeActiveWorkout()
    }

    func observeFinishedWorkouts() -> any AsyncSequence<[Workout], any Error> & Sendable {
        guard !failsFinishedWorkoutsRead.withLock({ $0 }) else {
            return AsyncThrowingStream<[Workout], any Error> { $0.finish(throwing: ReadError()) }
        }
        return base.observeFinishedWorkouts()
    }

    func observeWorkout(id: Int64) -> any AsyncSequence<Workout?, any Error> & Sendable {
        guard !failsWorkoutRead.withLock({ $0 }) else {
            return AsyncThrowingStream<Workout?, any Error> { $0.finish(throwing: ReadError()) }
        }
        return base.observeWorkout(id: id)
    }

    func observePreviousSets(exerciseIds: Set<Int64>)
        -> any AsyncSequence<[Int64: [WorkoutSet]], any Error> & Sendable
    {
        base.observePreviousSets(exerciseIds: exerciseIds)
    }

    func createWorkout(startedAt: Date, name: String?) async throws -> Int64 {
        try checkWrite()
        return try await base.createWorkout(startedAt: startedAt, name: name)
    }

    func observeFinishedWorkouts(in interval: DateInterval) -> any AsyncSequence<[Workout], any Error> & Sendable {
        finishedInInterval ?? base.observeFinishedWorkouts(in: interval)
    }

    func restoreWorkout(_ workout: Workout) async throws {
        try checkWrite()
        try await base.restoreWorkout(workout)
    }

    func saveEditedWorkout(_ workout: Workout) async throws {
        try checkWrite()
        try await base.saveEditedWorkout(workout)
    }

    func createWorkoutFromRoutine(routineId: Int64, startedAt: Date) async throws -> Int64? {
        try checkWrite()
        return try await base.createWorkoutFromRoutine(routineId: routineId, startedAt: startedAt)
    }

    func finishWorkout(id: Int64, finishedAt: Date) async throws {
        try checkWrite()
        try await base.finishWorkout(id: id, finishedAt: finishedAt)
    }

    func finishWorkoutKeepingCompletedSets(id: Int64, finishedAt: Date) async throws -> FinishWorkoutResult {
        try checkWrite()
        try await beforeFinish?(base, id)
        return try await base.finishWorkoutKeepingCompletedSets(id: id, finishedAt: finishedAt)
    }

    func deleteWorkout(id: Int64) async throws {
        await beforeDelete?()
        try checkWrite()
        try await base.deleteWorkout(id: id)
    }

    func addExercise(workoutId: Int64, exerciseId: Int64, targetReps: Int?, restSec: Int?) async throws -> Int64 {
        try checkWrite()
        return try await base.addExercise(
            workoutId: workoutId, exerciseId: exerciseId, targetReps: targetReps, restSec: restSec)
    }

    func addExercises(workoutId: Int64, exerciseIds: [Int64]) async throws {
        try checkWrite()
        try await base.addExercises(workoutId: workoutId, exerciseIds: exerciseIds)
    }

    func removeExercise(workoutExerciseId: Int64) async throws {
        try checkWrite()
        try await base.removeExercise(workoutExerciseId: workoutExerciseId)
    }

    func addSet(workoutExerciseId: Int64, set: WorkoutSet) async throws -> Int64 {
        try checkWrite()
        return try await base.addSet(workoutExerciseId: workoutExerciseId, set: set)
    }

    func updateSet(_ set: WorkoutSet) async throws {
        try checkWrite()
        try await base.updateSet(set)
    }

    func deleteSet(id: Int64) async throws {
        try checkWrite()
        try await base.deleteSet(id: id)
    }
}

/// Opsiyonel değer yayan gözlem dizisinin ilk (güncel) değeri; dizi hiç yaymazsa da `nil`.
func currentValue<Value>(_ sequence: any AsyncSequence<Value?, any Error>) async throws -> Value? {
    for try await value in sequence {
        return value
    }
    return nil
}
