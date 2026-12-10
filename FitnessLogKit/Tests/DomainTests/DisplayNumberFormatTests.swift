import Foundation
import Testing

@testable import Domain

struct DisplayNumberFormatTests {
    private let english = Locale(identifier: "en_US")
    private let turkish = Locale(identifier: "tr_TR")

    @Test func weightKeepsUpToTwoDecimalsRoundingHalfUp() {
        #expect(DisplayNumberFormat.weight(80, locale: turkish) == "80")
        #expect(DisplayNumberFormat.weight(82.5, locale: english) == "82.5")
        #expect(DisplayNumberFormat.weight(101.25, locale: turkish) == "101,25")
        #expect(DisplayNumberFormat.weight(2.345, locale: english) == "2.35")
        // 0.125 ikilikte tam: gerçek bir eşitlik, yarım çifte yuvarlama 0.12 verirdi.
        #expect(DisplayNumberFormat.weight(0.125, locale: english) == "0.13")
        #expect(DisplayNumberFormat.weight(61.234_969_95, locale: english) == "61.23")
    }

    @Test func weightGroupsThousandsWithTheLocalesSeparator() {
        #expect(DisplayNumberFormat.weight(1_101.25, locale: english) == "1,101.25")
        #expect(DisplayNumberFormat.weight(1_101.25, locale: turkish) == "1.101,25")
    }

    @Test func estimateKeepsOneDecimalRoundingHalfUp() {
        #expect(DisplayNumberFormat.estimate(107.666, locale: english) == "107.7")
        #expect(DisplayNumberFormat.estimate(107.666, locale: turkish) == "107,7")
        #expect(DisplayNumberFormat.estimate(100.05, locale: english) == "100.1")
        #expect(DisplayNumberFormat.estimate(101.25, locale: english) == "101.3")
        #expect(DisplayNumberFormat.estimate(100, locale: turkish) == "100")
    }

    @Test func volumeIsAWholeNumberRoundedHalfUpWithGrouping() {
        #expect(DisplayNumberFormat.volume(247.5, locale: english) == "248")
        #expect(DisplayNumberFormat.volume(247.4, locale: turkish) == "247")
        #expect(DisplayNumberFormat.volume(0, locale: turkish) == "0")
        #expect(DisplayNumberFormat.volume(4_250.5, locale: english) == "4,251")
        #expect(DisplayNumberFormat.volume(1_234_567, locale: turkish) == "1.234.567")
    }

    @Test func recordValueUsesTheFormatOfItsType() {
        #expect(DisplayNumberFormat.recordValue(101.25, type: .heaviestWeight, locale: turkish) == "101,25")
        #expect(DisplayNumberFormat.recordValue(107.666, type: .estimatedOneRepMax, locale: turkish) == "107,7")
        #expect(DisplayNumberFormat.recordValue(3_037.5, type: .workoutVolume, locale: turkish) == "3.038")
    }
}
