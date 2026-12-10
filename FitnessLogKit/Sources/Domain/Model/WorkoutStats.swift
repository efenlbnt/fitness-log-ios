import Foundation

extension Workout {
    /// Spec §7: Σ(`weightKg` × `reps`), yalnızca tamamlanmış ve iki değeri de dolu setler; `bodyweightReps`'te ek
    /// ağırlıkla (ek ağırlık yoksa set 0 sayılır); `duration` egzersizleri 0.
    public var totalVolumeKg: Double {
        exercises
            .filter { $0.exercise.type != .duration }
            .flatMap(\.sets)
            .reduce(0) { total, set in
                guard set.completed, let weightKg = set.weightKg, let reps = set.reps else { return total }
                return total + weightKg * Double(reps)
            }
    }

    /// `finishedAt - startedAt`; devam ediyorsa `nil`.
    public var duration: TimeInterval? {
        finishedAt.map { $0.timeIntervalSince(startedAt) }
    }
}
