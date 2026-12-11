import Foundation
import Testing

@testable import UI

/// Geçmiş ve detayın ortak biçimleri: hacim tam sayıya yarım yukarı yuvarlanır ve locale'e göre gruplanır; süre tam
/// dakikaya aşağı yuvarlanır (spec §7, §8 "hacim tam sayı; HALF_UP").
struct HistoryFormatTests {
    private let english = Locale(identifier: "en_US")
    private let turkish = Locale(identifier: "tr_TR")

    @Test func volumeIsRoundedHalfUpAndGroupedByLocale() {
        #expect(HistoryFormat.volume(4_249.5, unit: .kg, locale: english) == "4,250 kg")
        #expect(HistoryFormat.volume(4_249.49, unit: .kg, locale: english) == "4,249 kg")
        #expect(HistoryFormat.volume(4_250, unit: .kg, locale: turkish) == "4.250 kg")
        #expect(HistoryFormat.volume(0.5, unit: .kg, locale: english) == "1 kg")
        // lb'de hacim aynı toplamın lb karşılığı: 1.000 kg = 2.204,62 lb → 2.205.
        #expect(HistoryFormat.volume(1_000, unit: .lb, locale: english) == "2,205 lb")
    }

    @Test func durationIsRoundedDownToWholeMinutes() {
        #expect(HistoryFormat.duration(3_959, locale: english) == "1 hr, 5 min")
        #expect(HistoryFormat.duration(59, locale: english) == "0 min")
        #expect(HistoryFormat.duration(-5, locale: english) == "0 min")
    }
}
