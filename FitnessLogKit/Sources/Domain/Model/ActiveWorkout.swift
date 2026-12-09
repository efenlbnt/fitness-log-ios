import Foundation

/// Devam eden `workout` ve egzersizleri için "Önceki" ipuçları.
public struct ActiveWorkout: Sendable, Hashable {
    public var workout: Workout
    /// Egzersiz id'si → o egzersizin, onu içeren en son bitmiş antrenmandaki tamamlanmış setleri (sıralı; bkz.
    /// `WorkoutRepository.observePreviousSets(exerciseIds:)`). Geçmişi olmayan egzersizler anahtar olarak yoktur.
    public var previousSets: [Int64: [WorkoutSet]]

    public init(workout: Workout, previousSets: [Int64: [WorkoutSet]]) {
        self.workout = workout
        self.previousSets = previousSets
    }

    /// `exerciseId`'li egzersizin `setIndex`'teki setiyle (`WorkoutExercise.sets` içindeki 0 tabanlı indeks,
    /// `position` değil) aynı indeksteki önceki antrenman seti; yoksa `nil`. "Önceki" sütunu içindir; yer tutucu
    /// ve set tamamlama için `hint(for:setIndex:)` kullanılır.
    public func previousSet(exerciseId: Int64, setIndex: Int) -> WorkoutSet? {
        guard let sets = previousSets[exerciseId], sets.indices.contains(setIndex) else { return nil }
        return sets[setIndex]
    }

    /// `workoutExercise`'ın `setIndex`'teki setinin ipucu: boş alanlarında yer tutucu olarak görünür ve set
    /// tamamlanınca bu alanları doldurur. Varsa `previousSet(exerciseId:setIndex:)`; yoksa bu antrenmanda hemen
    /// üstteki set, girilmiş değerleriyle (tamamlanmış olsun olmasın, boş alanlar dahil olduğu gibi).
    ///
    /// Egzersizin `targetReps`'i varsa (rutinden başlatılmış) bu ipucunun boş `reps`'i hedef tekrarla dolar;
    /// hiç kaynak yoksa ipucu yalnızca hedef tekrardır. Hiçbiri yoksa `nil`.
    public func hint(for workoutExercise: WorkoutExercise, setIndex: Int) -> WorkoutSet? {
        let sets = workoutExercise.sets
        let setAbove = sets.indices.contains(setIndex - 1) ? sets[setIndex - 1] : nil
        let hint = previousSet(exerciseId: workoutExercise.exercise.id, setIndex: setIndex) ?? setAbove
        guard let targetReps = workoutExercise.targetReps else { return hint }
        var base = hint ?? WorkoutSet(position: setIndex)
        if base.reps == nil { base.reps = targetReps }
        return base
    }
}
