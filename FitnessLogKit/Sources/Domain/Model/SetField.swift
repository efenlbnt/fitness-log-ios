import Foundation

/// Egzersiz tipinin zorunlu tuttuğu bir set değeri.
public enum SetField: Sendable, Hashable {
    case weight
    case reps
    case duration
}

extension WorkoutSet {
    /// `type`'ın zorunlu tuttuğu ve bu sette boş olan alanlar: `weightReps` ağırlık + tekrar, `bodyweightReps`
    /// tekrar (ağırlık isteğe bağlı ek ağırlıktır), `duration` süre.
    public func missingFields(for type: ExerciseType) -> Set<SetField> {
        var missing: Set<SetField> = []
        switch type {
        case .weightReps:
            if weightKg == nil { missing.insert(.weight) }
            if reps == nil { missing.insert(.reps) }
        case .bodyweightReps:
            if reps == nil { missing.insert(.reps) }
        case .duration:
            if durationSec == nil { missing.insert(.duration) }
        }
        return missing
    }
}
