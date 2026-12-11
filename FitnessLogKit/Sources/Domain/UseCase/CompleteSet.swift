import Foundation

/// `CompleteSet`'in sonucu.
public enum CompleteSetResult: Sendable, Hashable {
    /// `set`, kaydedilen değerlerle (ipucundan alınanlar dahil) tamamlanmış settir.
    case completed(WorkoutSet)
    /// Hiçbir şey kaydedilmedi: `fields` boş ve ipucu onları dolduramadı.
    case missingValues(Set<SetField>)
}

/// Bir seti tamamlanmış olarak işaretler.
///
/// Tipin kullandığı boş alanlar ipucundan **alan bazında** doldurulur, yani tamamlanan set tam olarak ekranda
/// görüneni kaydeder (girilen değer, yoksa yer tutucu olarak görünen ipucu). Zorunlu alanlar: `weightReps` ağırlık
/// + tekrar, `bodyweightReps` tekrar (ağırlık isteğe bağlı ek ağırlık), `duration` süre. Tipin kullanmadığı
/// alanlara dokunulmaz.
///
/// Dinlenme sayacını başlatmak çağıranın işidir (`RestTimerState.restSec(for:defaultRestSec:)`). Tamamlamayı geri
/// almanın kuralı yoktur: set `completed = false` ile doğrudan `WorkoutRepository.updateSet` ile kaydedilir.
public struct CompleteSet: Sendable {
    private let repository: any WorkoutRepository

    public init(repository: any WorkoutRepository) {
        self.repository = repository
    }

    /// `set`'i `prepare(_:type:hint:)` ile hazırlar; tamamsa değerleri ve `completed = true`'yu **tek**
    /// `updateSet` çağrısıyla yazar (değer yazımı ile tamamlama arasında yarış olmaz).
    public func callAsFunction(_ set: WorkoutSet, type: ExerciseType, hint: WorkoutSet?) async throws
        -> CompleteSetResult
    {
        let result = Self.prepare(set, type: type, hint: hint)
        if case .completed(let completed) = result {
            try await repository.updateSet(completed)
        }
        return result
    }

    /// Hiçbir şey kaydetmeden `set`'in boş alanlarını `hint`'ten doldurur ve zorunlu alanları denetler.
    ///
    /// - Parameters:
    ///   - set: UI'da şu an girili değerlerle set (kayıtlı olandan yeni olabilir).
    ///   - type: Setin egzersizinin tipi.
    ///   - hint: Bu setin ipucu, bkz. `ActiveWorkout.hint(for:setIndex:)`.
    public static func prepare(_ set: WorkoutSet, type: ExerciseType, hint: WorkoutSet?) -> CompleteSetResult {
        var filled = set
        if let hint {
            switch type {
            case .weightReps, .bodyweightReps:
                filled.weightKg = set.weightKg ?? hint.weightKg
                filled.reps = set.reps ?? hint.reps
            case .duration:
                filled.durationSec = set.durationSec ?? hint.durationSec
            }
        }
        let missing = filled.missingFields(for: type)
        guard missing.isEmpty else { return .missingValues(missing) }
        filled.completed = true
        return .completed(filled)
    }
}
