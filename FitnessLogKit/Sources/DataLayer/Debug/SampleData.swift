#if DEBUG
    import Domain
    import Foundation
    import GRDB

    /// Yalnızca debug derlemesi: uygulamayı ~12 haftalık gerçekçi örnek veriyle doldurur (README ekran görüntüleri ve
    /// elle test için; spec §8). Sabit seed sayesinde veri "şimdi"ye göre her çalıştırmada aynıdır. Android'deki
    /// `SampleDataGenerator` ile aynı veri şekli.
    public struct SampleDataGenerator: Sendable {
        private let writer: any DatabaseWriter
        private let clock: AppClock

        public init(writer: any DatabaseWriter, clock: AppClock) {
            self.writer = writer
            self.clock = clock
        }

        /// Tüm antrenmanları (devam eden dahil; egzersiz ve setleri `CASCADE` ile) ve rutinleri siler. Egzersiz
        /// kütüphanesine dokunmaz. Dinlenme sayacını durdurmak çağıranın işidir. Android'deki gibi silinen bitmiş
        /// antrenmanlar sağlık senkron kuyruğuna girer (sağlık kayıtları da silinsin); kuyruk temizlenmez.
        public func deleteAll() async throws {
            let now = clock.now()
            try await writer.write { db in try Self.deleteAll(db, now: now) }
        }

        /// Tek transaction'da `deleteAll()` yapar, sonra Push / Pull / Legs rutinlerini ve son 12 haftanın geçmiş
        /// günlerine (bkz. `daysPerWeek`) rutinler sırayla dönen bitmiş antrenmanları yazar. Hazır egzersizler
        /// İngilizce adlarıyla bulunur; olmayan (veya arşivlenmiş) atlanır. Bugüne antrenman yazılmaz ve son
        /// `noDipDays` gün hafif gün olmaz (grafikler yükselişle biter). Haftalar `calendar`'ın hafta başlangıcına
        /// göredir. Android'deki gibi yazılan antrenmanlar sağlık senkron kuyruğuna girer.
        @discardableResult
        public func generate(calendar: Calendar) async throws -> (workouts: Int, routines: Int) {
            let now = clock.now()
            return try await writer.write { db in
                try Self.deleteAll(db, now: now)
                let builtIn = try Dictionary(
                    ExerciseRecord
                        .filter(Column("is_custom") == false && Column("is_archived") == false)
                        .fetchAll(db)
                        .map { ($0.name, $0) },
                    uniquingKeysWith: { first, _ in first }
                )
                let routines = program.map { plan in
                    ResolvedRoutine(
                        name: plan.name,
                        exercises: plan.exercises.compactMap { exercise in
                            builtIn[exercise.name].map { (exercise, $0) }
                        }
                    )
                }
                for routine in routines {
                    try insertRoutine(routine, db)
                }

                var random = SeededRandom(seed: seed)
                let today = calendar.startOfDay(for: now)
                let dates = workoutDates(today: today, calendar: calendar, random: &random)
                guard let firstDate = dates.first else { return (0, routines.count) }
                let spanDays = Double(days(from: firstDate, to: today, calendar: calendar))
                for (index, date) in dates.enumerated() {
                    let day = WorkoutDay(
                        progress: Double(days(from: firstDate, to: date, calendar: calendar)) / spanDays,
                        allowDip: days(from: date, to: today, calendar: calendar) > noDipDays,
                        startedAt: startTime(on: date, calendar: calendar, random: &random)
                    )
                    let workoutId = try insertWorkout(routines[index % routines.count], on: day, random: &random, db)
                    try HealthSyncQueue.enqueue(db, workoutId: workoutId, now: now)
                }
                return (dates.count, routines.count)
            }
        }

        private static func deleteAll(_ db: Database, now: Date) throws {
            let finishedIds = try Int64.fetchAll(db, sql: "SELECT id FROM workout WHERE finished_at IS NOT NULL")
            try WorkoutRecord.deleteAll(db)
            for id in finishedIds {
                try HealthSyncQueue.enqueue(db, workoutId: id, now: now)
            }
            try RoutineRecord.deleteAll(db)
        }
    }

    // MARK: - Program

    /// Örnek rutinin bir egzersizi. `start` ve `end` ilk ve son antrenmandaki değerler: `weightReps` için kg
    /// (`targetReps` tekrarla), `bodyweightReps` için tekrar, `duration` için saniye.
    private struct ExercisePlan {
        let name: String
        let sets: Int
        let targetReps: Int?
        let restSec: Int
        let start: Double
        let end: Double
    }

    private struct RoutinePlan {
        let name: String
        let exercises: [ExercisePlan]
    }

    /// Bir örnek antrenmanın günü. `progress`: 0 = ilk antrenman, 1 = bugün; `allowDip`: hafif gün olabilir mi.
    private struct WorkoutDay {
        let progress: Double
        let allowDip: Bool
        let startedAt: Date
    }

    /// Plandaki egzersizlerden kütüphanede bulunanlar.
    private struct ResolvedRoutine {
        let name: String
        let exercises: [(plan: ExercisePlan, record: ExerciseRecord)]
    }

    private let program = [
        RoutinePlan(
            name: "Push",
            exercises: [
                ExercisePlan(name: "Bench Press", sets: 4, targetReps: 8, restSec: 120, start: 60, end: 80),
                ExercisePlan(name: "Overhead Press", sets: 3, targetReps: 8, restSec: 120, start: 35, end: 47.5),
                ExercisePlan(name: "Dips", sets: 3, targetReps: 10, restSec: 90, start: 8, end: 12),
                ExercisePlan(name: "Triceps Pushdown", sets: 3, targetReps: 12, restSec: 60, start: 20, end: 30),
            ]
        ),
        RoutinePlan(
            name: "Pull",
            exercises: [
                ExercisePlan(name: "Deadlift", sets: 3, targetReps: 5, restSec: 180, start: 100, end: 140),
                ExercisePlan(name: "Barbell Row", sets: 4, targetReps: 8, restSec: 120, start: 50, end: 70),
                ExercisePlan(name: "Pull-Up", sets: 3, targetReps: 8, restSec: 90, start: 5, end: 10),
                ExercisePlan(name: "Barbell Curl", sets: 3, targetReps: 10, restSec: 60, start: 25, end: 35),
            ]
        ),
        RoutinePlan(
            name: "Legs",
            exercises: [
                ExercisePlan(name: "Squat", sets: 4, targetReps: 6, restSec: 180, start: 80, end: 115),
                ExercisePlan(name: "Romanian Deadlift", sets: 3, targetReps: 8, restSec: 120, start: 70, end: 95),
                ExercisePlan(name: "Leg Press", sets: 3, targetReps: 10, restSec: 90, start: 120, end: 180),
                ExercisePlan(name: "Plank", sets: 3, targetReps: nil, restSec: 60, start: 45, end: 90),
            ]
        ),
    ]

    /// Son 12 haftanın her birindeki farklı antrenman günü sayısı, eskiden yeniye, son eleman bu hafta: 2–3 gün ve bir
    /// boş hafta (haftalık seri orada kırılır), sonra 4–5 gün. Toplam 40.
    private let daysPerWeek = [2, 3, 2, 0, 3, 3, 4, 5, 4, 5, 4, 5]

    private let seed: UInt64 = 7
    private let startHours = [7, 18]
    private let startJitterSteps = 18
    private let minuteStep = 5
    private let minDurationMinutes = 45
    private let maxDurationMinutes = 80

    /// Bir antrenmanın hafif gün (kötü gün veya deload) olma olasılığı; 1RM grafiği düz çizgi olmasın.
    private let dipChance = 0.15
    private let dipFactor = 0.9

    /// Bugünden bu kadar gün öncesi ve sonrası hiç hafif gün olmaz.
    private let noDipDays = 7

    /// Egzersizin son seti en fazla bu kadar tekrar (süreli egzersizde 5 sn'lik adım) eksik kalır.
    private let maxLastSetShortfall = 2
    private let weightStepKg = 2.5
    private let durationStepSec = 5

    // MARK: - Yazma

    private func insertRoutine(_ routine: ResolvedRoutine, _ db: Database) throws {
        var record = RoutineRecord(id: nil, name: routine.name)
        try record.insert(db)
        for (position, item) in routine.exercises.enumerated() {
            var exercise = RoutineExerciseRecord(
                id: nil,
                routineId: try requireId(record.id),
                exerciseId: try requireId(item.record.id),
                position: position,
                targetSets: item.plan.sets,
                targetReps: item.plan.targetReps,
                restSec: item.plan.restSec
            )
            try exercise.insert(db)
        }
    }

    /// Bitmiş antrenmanı egzersiz ve setleriyle yazar, id'sini döndürür.
    private func insertWorkout(
        _ routine: ResolvedRoutine,
        on day: WorkoutDay,
        random: inout SeededRandom,
        _ db: Database
    ) throws -> Int64 {
        let startedAt = day.startedAt
        let minutes = minDurationMinutes + random.int(below: maxDurationMinutes - minDurationMinutes + 1)
        var workout = WorkoutRecord(
            id: nil,
            startedAt: startedAt.epochMillis,
            finishedAt: startedAt.addingTimeInterval(Double(minutes) * 60).epochMillis,
            name: routine.name,
            note: nil
        )
        try workout.insert(db)
        let workoutId = try requireId(workout.id)
        for (position, item) in routine.exercises.enumerated() {
            var exercise = WorkoutExerciseRecord(
                id: nil,
                workoutId: workoutId,
                exerciseId: try requireId(item.record.id),
                position: position,
                targetReps: item.plan.targetReps,
                restSec: item.plan.restSec
            )
            try exercise.insert(db)
            let exerciseId = try requireId(exercise.id)
            for var set in try sets(item.plan, type: item.record.type, day: day, &random) {
                set.workoutExerciseId = exerciseId
                try set.insert(db)
            }
        }
        return workoutId
    }

    private func requireId(_ id: Int64?) throws -> Int64 {
        guard let id else { throw CorruptDataError(description: "Eklenen satırın id'si yok") }
        return id
    }

    // MARK: - Üretim

    /// Her `daysPerWeek` haftasından rastgele seçilmiş, bugünden önceki günler (gün başı), eskiden yeniye. Bu haftanın
    /// günleri yalnızca bugünden önceki günlerden seçilir.
    private func workoutDates(today: Date, calendar: Calendar, random: inout SeededRandom) -> [Date] {
        guard let currentWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }
        var dates: [Date] = []
        for (index, count) in daysPerWeek.enumerated() {
            guard
                let weekStart = calendar.date(
                    byAdding: .weekOfYear, value: index - (daysPerWeek.count - 1), to: currentWeek)
            else { continue }
            let candidates = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekStart) }
                .filter { $0 < today }
            dates += random.shuffled(candidates).prefix(count).sorted()
        }
        return dates
    }

    /// Sabah (07:00–08:30) veya akşam (18:00–19:30), 5 dakikalık adımlarla.
    private func startTime(on day: Date, calendar: Calendar, random: inout SeededRandom) -> Date {
        let hour = startHours[random.int(below: startHours.count)]
        let minute = random.int(below: startJitterSteps + 1) * minuteStep
        return calendar.date(byAdding: .minute, value: hour * 60 + minute, to: day) ?? day
    }

    /// `day.progress`'te planın başlangıç ve bitiş değerleri arasındaki tamamlanmış setler; `day.allowDip` ise bazen
    /// daha hafif (bkz. `dipChance`).
    private func sets(
        _ plan: ExercisePlan,
        type: String,
        day: WorkoutDay,
        _ random: inout SeededRandom
    ) throws -> [WorkoutSetRecord] {
        let dip = random.double() < dipChance && day.allowDip ? dipFactor : 1
        let value = (plan.start + (plan.end - plan.start) * day.progress) * dip
        return try (0..<plan.sets).map { position in
            let shortfall = position == plan.sets - 1 ? random.int(below: maxLastSetShortfall + 1) : 0
            var set = WorkoutSetRecord(
                id: nil, workoutExerciseId: 0, position: position, weightKg: nil, reps: nil, durationSec: nil, rpe: nil,
                completed: true)
            switch ExerciseType(rawValue: type) {
            case .weightReps:
                set.weightKg = (value / weightStepKg).rounded() * weightStepKg
                set.reps = (plan.targetReps ?? 0) - shortfall
            case .bodyweightReps:
                set.reps = Int(value.rounded()) - shortfall
            case .duration:
                set.durationSec = (Int((value / Double(durationStepSec)).rounded()) - shortfall) * durationStepSec
            case nil:
                throw CorruptDataError(description: "Bilinmeyen egzersiz tipi: \(type)")
            }
            return set
        }
    }

    private func days(from start: Date, to end: Date, calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }

    /// Sabit seed'li deterministik üreteç (SplitMix64). Standart kütüphanenin `shuffled(using:)` / `random(in:using:)`
    /// algoritmalarına bağlı kalmamak için karıştırma ve aralık seçimi de burada.
    private struct SeededRandom {
        private var state: UInt64

        init(seed: UInt64) {
            state = seed
        }

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var value = state
            value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
            value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
            return value ^ (value >> 31)
        }

        /// `0..<bound` aralığında (küçük sınırlar için ihmal edilebilir modulo sapmasıyla).
        mutating func int(below bound: Int) -> Int {
            Int(next() % UInt64(bound))
        }

        /// `[0, 1)` aralığında.
        mutating func double() -> Double {
            Double(next() >> 11) * 0x1p-53
        }

        /// Fisher–Yates.
        mutating func shuffled<T>(_ elements: [T]) -> [T] {
            var result = elements
            for index in result.indices.reversed() where index > 0 {
                result.swapAt(index, int(below: index + 1))
            }
            return result
        }
    }
#endif
