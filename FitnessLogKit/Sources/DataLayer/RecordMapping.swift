import Domain
import Foundation

// Kayıt ↔ domain eşlemeleri. Domain'de kaydedilmemiş id `0`, kayıtta `nil`dir.

/// Saklanan bir değer domain modeline çevrilemedi. Şema ve yabancı anahtarlar doğruysa oluşmaz.
struct CorruptDataError: Error, CustomStringConvertible {
    let description: String
}

// MARK: - Zaman (spec §3: epoch milisaniye) — dönüşümün tek yeri

extension Date {
    init(epochMillis: Int64) {
        self.init(timeIntervalSince1970: Double(epochMillis) / 1000)
    }

    /// ms altı en yakın milisaniyeye yuvarlanır (kırpılmaz; bkz. `GRDBSchemaTests`).
    var epochMillis: Int64 {
        Int64((timeIntervalSince1970 * 1000).rounded())
    }
}

private func recordId(_ id: Int64) -> Int64? {
    id == 0 ? nil : id
}

private func decodeEnum<T: RawRepresentable<String>>(_ raw: String, column: String) throws -> T {
    guard let value = T(rawValue: raw) else {
        throw CorruptDataError(description: "Bilinmeyen \(column) değeri: \(raw)")
    }
    return value
}

// MARK: - Exercise

extension ExerciseRecord {
    init(_ exercise: Exercise) {
        self.init(
            id: recordId(exercise.id),
            name: exercise.name,
            nameTr: exercise.nameTr,
            muscleGroup: exercise.muscleGroup.rawValue,
            equipment: exercise.equipment.rawValue,
            type: exercise.type.rawValue,
            isCustom: exercise.isCustom,
            isArchived: exercise.isArchived
        )
    }

    func toDomain() throws -> Exercise {
        Exercise(
            id: id ?? 0,
            name: name,
            nameTr: nameTr,
            muscleGroup: try decodeEnum(muscleGroup, column: "muscle_group"),
            equipment: try decodeEnum(equipment, column: "equipment"),
            type: try decodeEnum(type, column: "type"),
            isCustom: isCustom,
            isArchived: isArchived
        )
    }
}

// MARK: - Workout

extension WorkoutRecord {
    init(startedAt: Date, name: String?) {
        self.init(id: nil, startedAt: startedAt.epochMillis, finishedAt: nil, name: name, note: nil)
    }

    func toDomain(exercises: [WorkoutExercise]) -> Workout {
        Workout(
            id: id ?? 0,
            startedAt: Date(epochMillis: startedAt),
            finishedAt: finishedAt.map(Date.init(epochMillis:)),
            name: name,
            note: note,
            exercises: exercises
        )
    }
}

extension WorkoutExerciseRecord {
    func toDomain(exercise: Exercise, sets: [WorkoutSet]) -> WorkoutExercise {
        WorkoutExercise(
            id: id ?? 0,
            exercise: exercise,
            position: position,
            targetReps: targetReps,
            restSec: restSec,
            sets: sets
        )
    }
}

extension WorkoutSetRecord {
    init(_ set: WorkoutSet, workoutExerciseId: Int64, position: Int) {
        self.init(
            id: nil,
            workoutExerciseId: workoutExerciseId,
            position: position,
            weightKg: set.weightKg,
            reps: set.reps,
            durationSec: set.durationSec,
            rpe: set.rpe,
            completed: set.completed
        )
    }

    func toDomain() -> WorkoutSet {
        WorkoutSet(
            id: id ?? 0,
            position: position,
            weightKg: weightKg,
            reps: reps,
            durationSec: durationSec,
            rpe: rpe,
            completed: completed
        )
    }
}

// MARK: - Routine

extension RoutineRecord {
    func toDomain(exercises: [RoutineExercise]) -> Routine {
        Routine(id: id ?? 0, name: name, exercises: exercises)
    }
}

extension RoutineExerciseRecord {
    init(_ routineExercise: RoutineExercise, routineId: Int64) {
        self.init(
            id: nil,
            routineId: routineId,
            exerciseId: routineExercise.exercise.id,
            position: routineExercise.position,
            targetSets: routineExercise.targetSets,
            targetReps: routineExercise.targetReps,
            restSec: routineExercise.restSec
        )
    }

    func toDomain(exercise: Exercise) -> RoutineExercise {
        RoutineExercise(
            id: id ?? 0,
            exercise: exercise,
            position: position,
            targetSets: targetSets,
            targetReps: targetReps,
            restSec: restSec
        )
    }
}

// MARK: - Sağlık senkron kuyruğu

extension HealthSyncQueueRecord {
    func toDomain() -> PendingHealthSync {
        PendingHealthSync(workoutId: workoutId, version: version)
    }
}
