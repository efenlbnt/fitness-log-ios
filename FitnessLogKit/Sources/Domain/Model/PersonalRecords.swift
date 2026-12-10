import Foundation

// Kişisel rekorlar ve tahmini 1RM (spec §8).
//
// Yalnızca `weightReps` egzersizlerinin rekoru ve 1RM'i vardır ve yalnızca "sayılan" setleri hesaba girer:
// tamamlanmış, ağırlığı ve tekrarı dolu setler (hacme giren setlerle aynı). Egzersizler `Exercise.id` ile eşlenir;
// bir egzersiz antrenmanda birden fazla kez geçiyorsa geçişleri birlikte sayılır. Kurallar ve sınır durumları
// Android v1.0.0 (`PersonalRecords.kt`) ile birebir aynıdır.

/// Rekor karşılaştırmasında bundan yakın değerler eşit sayılır. Kayan nokta matematiksel olarak eşit değerleri son
/// hanede farklı hesaplayabilir (ör. 70 × 10'un 1RM'i 93.33333333333333, 80 × 5'inki 93.33333333333334). Ağırlıklar en
/// fazla 2 ondalıklıdır, gerçek farklar çok daha büyüktür.
public let recordEpsilonKg = 1e-6

extension Double {
    /// Bu değer `other`'dan `recordEpsilonKg`'den fazla büyükse `true`: "rekor kırar" kesin testi.
    func beatsRecord(_ other: Double) -> Bool {
        self - other > recordEpsilonKg
    }
}

/// Epley formülüyle tahmini 1RM, kg: `weightKg × (1 + reps / 30)`. Tek tekrar gerçek 1RM'dir; `reps == 1` ise
/// `weightKg`'nin kendisi (Epley %3 fazla verirdi).
public func estimatedOneRepMaxKg(weightKg: Double, reps: Int) -> Double {
    reps == 1 ? weightKg : weightKg * (1 + Double(reps) / 30)
}

/// `weightReps` egzersizi başına tutulan rekor türleri. `rawValue` Android'deki enum adıdır.
public enum RecordType: String, CaseIterable, Sendable {
    /// Tek setin en yüksek ağırlığı.
    case heaviestWeight = "HEAVIEST_WEIGHT"
    /// Tek setin en yüksek tahmini 1RM'i (`estimatedOneRepMaxKg`).
    case estimatedOneRepMax = "ESTIMATED_ONE_REP_MAX"
    /// Egzersizin tek antrenmandaki en yüksek hacmi (Σ ağırlık × tekrar).
    case workoutVolume = "WORKOUT_VOLUME"
}

/// Bir rekor değeri ve kırıldığı yer.
public struct RecordValue: Sendable, Hashable {
    /// Rekor, kg.
    public var valueKg: Double
    /// Bu değere ilk ulaşan antrenman (sonraki bir eşitlik onu devralmaz).
    public var workoutId: Int64
    /// O antrenmanın `startedAt`'i.
    public var achievedAt: Date

    public init(valueKg: Double, workoutId: Int64, achievedAt: Date) {
        self.valueKg = valueKg
        self.workoutId = workoutId
        self.achievedAt = achievedAt
    }
}

/// Bir `weightReps` egzersizinin tüm zamanlar rekorları (bkz. `RecordType`).
public struct PersonalRecords: Sendable, Hashable {
    public var heaviestWeight: RecordValue
    public var estimatedOneRepMax: RecordValue
    public var workoutVolume: RecordValue

    public init(heaviestWeight: RecordValue, estimatedOneRepMax: RecordValue, workoutVolume: RecordValue) {
        self.heaviestWeight = heaviestWeight
        self.estimatedOneRepMax = estimatedOneRepMax
        self.workoutVolume = workoutVolume
    }

    /// `workouts`'taki (bitmiş antrenmanlar) en az bir sayılan seti olan her `weightReps` egzersizinin rekorları,
    /// `Exercise.id` anahtarlı. Antrenmanlar `startedAt` (sonra id) sırasıyla işlenir; rekor yalnızca kesin büyük
    /// (`recordEpsilonKg`'den fazla) değerle sonraki antrenmana geçer, yani eşitlikte önceki antrenman kalır.
    public static func all(in workouts: [Workout]) -> [Int64: PersonalRecords] {
        var records: [Int64: PersonalRecords] = [:]
        for workout in workouts.sorted(by: { ($0.startedAt, $0.id) < ($1.startedAt, $1.id) }) {
            for best in workout.weightRepsBests() {
                let candidate = PersonalRecords(
                    heaviestWeight: RecordValue(
                        valueKg: best.heaviestKg, workoutId: workout.id, achievedAt: workout.startedAt),
                    estimatedOneRepMax: RecordValue(
                        valueKg: best.oneRepMaxKg, workoutId: workout.id, achievedAt: workout.startedAt),
                    workoutVolume: RecordValue(
                        valueKg: best.volumeKg, workoutId: workout.id, achievedAt: workout.startedAt)
                )
                guard let current = records[best.exercise.id] else {
                    records[best.exercise.id] = candidate
                    continue
                }
                records[best.exercise.id] = PersonalRecords(
                    heaviestWeight: higher(current.heaviestWeight, candidate.heaviestWeight),
                    estimatedOneRepMax: higher(current.estimatedOneRepMax, candidate.estimatedOneRepMax),
                    workoutVolume: higher(current.workoutVolume, candidate.workoutVolume)
                )
            }
        }
        return records
    }

    /// `workouts`'ta en az bir sayılan seti olan `weightReps` egzersizleri, her biri bir kez, en son yapılan önce.
    /// Rekoru ve 1RM geçmişi olan (grafikte seçilebilecek) egzersizler bunlardır.
    public static func exercises(in workouts: [Workout]) -> [Exercise] {
        let newestFirst = workouts.sorted { ($0.startedAt, $0.id) > ($1.startedAt, $1.id) }
        var seen: Set<Int64> = []
        return newestFirst.flatMap { $0.weightRepsBests().map(\.exercise) }.filter { seen.insert($0.id).inserted }
    }

    /// Büyük olan rekor; eşitlikte (bkz. `recordEpsilonKg`) `current` (önceki).
    private static func higher(_ current: RecordValue, _ candidate: RecordValue) -> RecordValue {
        candidate.valueKg.beatsRecord(current.valueKg) ? candidate : current
    }
}

/// Bir antrenmanın kırdığı rekor.
public struct NewRecord: Sendable, Hashable {
    public var exercise: Exercise
    public var type: RecordType
    /// Yeni rekor, kg.
    public var valueKg: Double
    /// Bu antrenmandan önceki rekor, kg; her zaman `valueKg`'den `recordEpsilonKg`'den fazla küçüktür.
    public var previousKg: Double

    public init(exercise: Exercise, type: RecordType, valueKg: Double, previousKg: Double) {
        self.exercise = exercise
        self.type = type
        self.valueKg = valueKg
        self.previousKg = previousKg
    }

    /// `workout`'un, `finishedWorkouts` içinde ondan önce başlamış (`startedAt` kesin küçük; listede kendisi varsa
    /// yok sayılır) antrenmanlara göre kırdığı rekorlar.
    ///
    /// Rekor yalnızca antrenmandaki en iyi değer önceki rekordan kesin büyükse (`recordEpsilonKg`'den fazla) kırılır;
    /// eşitlik ve ilk kez yapılan egzersiz rekor değildir. Üç `RecordType` de raporlanır; sıra egzersizin antrenmandaki
    /// ilk geçişi, sonra `RecordType` sırasıdır. Kırılan yoksa boş.
    public static func detect(in workout: Workout, comparedWith finishedWorkouts: [Workout]) -> [NewRecord] {
        let before = PersonalRecords.all(in: finishedWorkouts.filter { $0.startedAt < workout.startedAt })
        return workout.weightRepsBests().flatMap { best -> [NewRecord] in
            guard let previous = before[best.exercise.id] else { return [] }
            return [
                NewRecord(
                    exercise: best.exercise, type: .heaviestWeight, valueKg: best.heaviestKg,
                    previousKg: previous.heaviestWeight.valueKg),
                NewRecord(
                    exercise: best.exercise, type: .estimatedOneRepMax, valueKg: best.oneRepMaxKg,
                    previousKg: previous.estimatedOneRepMax.valueKg),
                NewRecord(
                    exercise: best.exercise, type: .workoutVolume, valueKg: best.volumeKg,
                    previousKg: previous.workoutVolume.valueKg),
            ]
            .filter { $0.valueKg.beatsRecord($0.previousKg) }
        }
    }
}

/// Bir egzersizin tek antrenmandaki en iyi değerleri.
struct ExerciseBest {
    var exercise: Exercise
    var heaviestKg: Double
    var oneRepMaxKg: Double
    var volumeKg: Double
}

extension Workout {
    /// En az bir sayılan seti olan her `weightReps` egzersizinin en iyi değerleri, egzersizin ilk geçiş sırasıyla.
    func weightRepsBests() -> [ExerciseBest] {
        let weightReps = exercises.filter { $0.exercise.type == .weightReps }
        let occurrences = Dictionary(grouping: weightReps, by: \.exercise.id)
        var seen: Set<Int64> = []
        return weightReps.compactMap { first -> ExerciseBest? in
            guard seen.insert(first.exercise.id).inserted else { return nil }
            let sets = (occurrences[first.exercise.id] ?? []).flatMap(\.sets).compactMap(\.scoringLift)
            guard !sets.isEmpty else { return nil }
            return ExerciseBest(
                exercise: first.exercise,
                heaviestKg: sets.map(\.weightKg).max() ?? 0,
                oneRepMaxKg: sets.map { estimatedOneRepMaxKg(weightKg: $0.weightKg, reps: $0.reps) }.max() ?? 0,
                volumeKg: sets.reduce(0) { $0 + $1.weightKg * Double($1.reps) }
            )
        }
    }
}

extension WorkoutSet {
    /// Sayılan setin (tamamlanmış, ağırlığı ve tekrarı dolu) ağırlığı ve tekrarı; aksi halde `nil`.
    fileprivate var scoringLift: (weightKg: Double, reps: Int)? {
        guard completed, let weightKg, let reps else { return nil }
        return (weightKg, reps)
    }
}
