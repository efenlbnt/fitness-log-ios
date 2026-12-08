import Foundation

/// Bir egzersizde `WorkoutSet`'in hangi alanlarının anlamlı olduğunu belirler. Mesafe tipi yoktur.
/// `rawValue` Android'deki enum adıyla birebir aynıdır (spec §3).
public enum ExerciseType: String, CaseIterable, Sendable {
    /// Ağırlık + tekrar (ör. bench press): `weightKg` ve `reps`.
    case weightReps = "WEIGHT_REPS"
    /// Tekrar + isteğe bağlı ek ağırlık (ör. barfiks): `reps`, isteğe bağlı `weightKg`.
    case bodyweightReps = "BODYWEIGHT_REPS"
    /// Süreli tutuş (ör. plank): `durationSec`.
    case duration = "DURATION"
}
