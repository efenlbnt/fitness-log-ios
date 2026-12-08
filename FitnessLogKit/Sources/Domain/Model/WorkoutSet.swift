import Foundation

/// Bir `WorkoutExercise` içindeki tek set. Hangi alanların dolu olduğu `ExerciseType`'a bağlıdır.
public struct WorkoutSet: Sendable, Hashable {
    /// Kaydedilene kadar `0`.
    public var id: Int64
    /// Egzersiz içindeki sıra, 0'dan başlar.
    public var position: Int
    /// Her zaman kg (dönüşüm yalnızca UI'da). `bodyweightReps` için ek ağırlık; yoksa `nil`.
    public var weightKg: Double?
    /// Tekrar; `duration` tipinde `nil`.
    public var reps: Int?
    /// Süre, saniye; yalnızca `duration` tipinde.
    public var durationSec: Int?
    /// İsteğe bağlı algılanan zorlanma.
    public var rpe: Double?
    /// Kullanıcı seti işaretlediyse `true`. İstatistiklere yalnızca tamamlanan setler girer.
    public var completed: Bool

    public init(
        id: Int64 = 0,
        position: Int,
        weightKg: Double? = nil,
        reps: Int? = nil,
        durationSec: Int? = nil,
        rpe: Double? = nil,
        completed: Bool = false
    ) {
        self.id = id
        self.position = position
        self.weightKg = weightKg
        self.reps = reps
        self.durationSec = durationSec
        self.rpe = rpe
        self.completed = completed
    }
}
