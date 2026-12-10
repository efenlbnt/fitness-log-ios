import Foundation

/// 1RM grafiğinin zaman aralığı: 1A / 3A / 1Y / Tümü (spec §8).
public enum ProgressRange: CaseIterable, Sendable {
    case month
    case threeMonths
    case year
    case all

    /// Aralık `today` ile bitince dahil olan ilk an: 1 ay / 3 ay / 1 yıl önceki günün `calendar`'daki ilk anı (ör.
    /// 2026-12-04 için `month` → 2026-11-04 00:00); `all` için `nil`. Önceki ayda olmayan gün o ayın son gününe
    /// çekilir (31 Mart → 28/29 Şubat).
    public func startDate(today: Date, calendar: Calendar) -> Date? {
        let back: DateComponents
        switch self {
        case .month: back = DateComponents(month: -1)
        case .threeMonths: back = DateComponents(month: -3)
        case .year: back = DateComponents(year: -1)
        case .all: return nil
        }
        guard let date = calendar.date(byAdding: back, to: today) else {
            preconditionFailure("Takvim \(calendar.identifier) tarih ekleyemedi")
        }
        return calendar.startOfDay(for: date)
    }
}

/// Bir egzersizin 1RM geçmişinde tek nokta.
public struct OneRepMaxPoint: Sendable, Hashable {
    public var workoutId: Int64
    /// Antrenmanın `startedAt`'i; grafik gerçek zaman ekseni kullanır.
    public var date: Date
    /// Egzersizin o antrenmandaki sayılan setlerinin en yüksek `estimatedOneRepMaxKg`'i.
    public var oneRepMaxKg: Double

    public init(workoutId: Int64, date: Date, oneRepMaxKg: Double) {
        self.workoutId = workoutId
        self.date = date
        self.oneRepMaxKg = oneRepMaxKg
    }

    /// `exerciseId`'li egzersizin 1RM geçmişi: `workouts` (bitmiş antrenmanlar) içinde o egzersizin sayılan seti
    /// olan her antrenman için bir nokta, eskiden yeniye (`startedAt`, sonra id). `start` verilirse yalnızca
    /// `startedAt >= start` olanlar (bkz. `ProgressRange.startDate(today:calendar:)`). Egzersiz `weightReps` değilse
    /// boş (hangi setlerin sayıldığı için bkz. `PersonalRecords`).
    public static func history(in workouts: [Workout], exerciseId: Int64, from start: Date?) -> [OneRepMaxPoint] {
        workouts
            .filter { workout in start.map { workout.startedAt >= $0 } ?? true }
            .sorted { ($0.startedAt, $0.id) < ($1.startedAt, $1.id) }
            .compactMap { workout in
                workout.weightRepsBests().first { $0.exercise.id == exerciseId }.map {
                    OneRepMaxPoint(workoutId: workout.id, date: workout.startedAt, oneRepMaxKg: $0.oneRepMaxKg)
                }
            }
    }
}
