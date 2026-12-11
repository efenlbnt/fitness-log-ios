import Foundation
import Testing

@testable import Domain

struct SetInputFormatTests {
    @Test func parseWeightAcceptsCommaAndDotWithAtMostTwoDecimals() {
        #expect(SetInputFormat.parseWeight("80") == 80)
        #expect(SetInputFormat.parseWeight("82,5") == 82.5)
        #expect(SetInputFormat.parseWeight(" 82.25 ") == 82.25)
        // Sondaki ayırıcı, "82,5" yazılırken alanın ara hâlidir.
        #expect(SetInputFormat.parseWeight("82,") == 82)
    }

    @Test(arguments: ["", "abc", "82,555", "1.2.3", "-5", ",5", "82 kg", "٨٢"])
    func parseWeightRejectsInvalidText(text: String) {
        #expect(SetInputFormat.parseWeight(text) == nil)
    }

    @Test func parseRepsAcceptsPositiveWholeNumbers() {
        #expect(SetInputFormat.parseReps(" 8 ") == 8)
    }

    @Test(arguments: ["", "0", "-1", "8.5", "x", "99999999999999999999"])
    func parseRepsRejectsInvalidText(text: String) {
        #expect(SetInputFormat.parseReps(text) == nil)
    }

    @Test func parseDurationAcceptsSecondsOrMinutesColonSeconds() {
        #expect(SetInputFormat.parseDurationSec("90") == 90)
        #expect(SetInputFormat.parseDurationSec("1:30") == 90)
        #expect(SetInputFormat.parseDurationSec("0:45") == 45)
    }

    @Test(arguments: ["", "0", "0:00", "1:60", "1:5", "1:30:00", "abc"])
    func parseDurationRejectsInvalidText(text: String) {
        #expect(SetInputFormat.parseDurationSec(text) == nil)
    }

    @Test func formatWeightUsesLocaleSeparatorWithoutNeedlessDecimals() {
        let turkish = Locale(identifier: "tr_TR")
        let english = Locale(identifier: "en_US")

        #expect(SetInputFormat.formatWeight(80, unit: .kg, locale: turkish) == "80")
        #expect(SetInputFormat.formatWeight(82.5, unit: .kg, locale: turkish) == "82,5")
        #expect(SetInputFormat.formatWeight(82.5, unit: .kg, locale: english) == "82.5")
        #expect(SetInputFormat.formatWeight(82.25, unit: .kg, locale: english) == "82.25")
        #expect(SetInputFormat.formatWeight(82.05, unit: .kg, locale: english) == "82.05")
        #expect(SetInputFormat.formatWeight(61.234_969_95, unit: .kg, locale: english) == "61.23")
    }

    @Test func weightIsParsedInTheUnitAndStoredAsKg() {
        #expect(SetInputFormat.parseWeightKg("80", unit: .kg) == 80)
        #expect(SetInputFormat.parseWeightKg("135", unit: .lb) == 135 * WeightUnit.kgPerLb)
        #expect(SetInputFormat.parseWeightKg("82,555", unit: .lb) == nil)
    }

    @Test func formatWeightShowsTheUnit() {
        let english = Locale(identifier: "en_US")

        #expect(SetInputFormat.formatWeight(100, unit: .lb, locale: english) == "220.46")
        #expect(SetInputFormat.formatWeight(WeightUnit.kgPerLb * 2.5, unit: .lb, locale: english) == "2.5")
    }

    /// 135 lb → 61.23496995 kg → "135": birim gidiş-dönüşü kaymaz (spec §10).
    @Test func poundsRoundTripWithoutDrift() throws {
        let english = Locale(identifier: "en_US")
        let kg = try #require(SetInputFormat.parseWeightKg("135", unit: .lb))

        #expect(abs(kg - 61.234_969_95) < 1e-9)
        #expect(SetInputFormat.formatWeight(kg, unit: .kg, locale: english) == "61.23")
        #expect(SetInputFormat.formatWeight(kg, unit: .lb, locale: english) == "135")
    }

    @Test func formatDurationIsMinutesColonSeconds() {
        #expect(SetInputFormat.formatDuration(90) == "1:30")
        #expect(SetInputFormat.formatDuration(45) == "0:45")
        #expect(SetInputFormat.formatDuration(605) == "10:05")
    }
}
