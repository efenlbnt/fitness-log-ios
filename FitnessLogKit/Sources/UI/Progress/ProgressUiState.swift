import Domain
import Foundation

/// İlerleme sekmesinin durumu (spec §8). Tarihler ViewModel'e verilen takvimin saat dilimindedir, ağırlıklar kg.
struct ProgressUiState: Equatable {
    enum Content: Equatable {
        /// Bitmiş antrenmanlar henüz okunmadı.
        case loading
        /// Okuma hiç değer gelmeden başarısız oldu.
        case loadFailed
        /// Hiç bitmiş antrenman yok: grafikler yerine tek boş durum gösterilir.
        case empty
        case loaded(ProgressOverviewUi)
    }

    var content: Content
}

/// En az bir bitmiş antrenman varken gösterilenler.
struct ProgressOverviewUi: Equatable {
    /// İçinde bulunulan haftanın antrenman sayısı ve hacmi.
    var thisWeek: WeekSummary
    var streak: WeeklyStreak
    /// Son 12 hafta, eskiden yeniye; sonuncusu içinde bulunulan hafta.
    var weeklyVolumes: [WeekVolume]
    /// 1RM grafiğinde seçilebilecek egzersizler, görünen ada göre sıralı; yoksa boş.
    var exercises: [ProgressExerciseUi]
    /// 1RM grafiğinin egzersizi; yalnız `exercises` boşsa `nil`.
    var selectedExerciseId: Int64?
    var range: ProgressRange
    /// Seçili egzersizin `range` içindeki antrenman başına 1RM'i, eskiden yeniye.
    var oneRepMaxHistory: [OneRepMaxPoint]
    /// 1RM grafiğinin gerçek zaman ekseni: aralığın başından (Tümü'nde ilk noktadan) şimdiye.
    var oneRepMaxDomain: ClosedRange<Date>
    /// Seçili egzersizin tüm zamanlar rekorları; egzersiz seçili değilse `nil`.
    var records: PersonalRecords?
}

/// 1RM seçicisindeki egzersiz; ad uygulama diline göre çözülmüştür.
struct ProgressExerciseUi: Equatable, Identifiable {
    let id: Int64
    let displayName: String
}

enum ProgressUiEvent {
    /// 1RM grafiği bu egzersize geçer.
    case exerciseSelected(Int64)
    case rangeSelected(ProgressRange)
}

extension PersonalRecords {
    /// `type` türündeki rekor.
    subscript(type: RecordType) -> RecordValue {
        switch type {
        case .heaviestWeight: heaviestWeight
        case .estimatedOneRepMax: estimatedOneRepMax
        case .workoutVolume: workoutVolume
        }
    }
}
