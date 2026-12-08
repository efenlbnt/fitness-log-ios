import Foundation
import Testing

@testable import UI

struct LocalizationTests {
    @Test func stringCatalogShipsEnglishAndTurkish() {
        let localizations = Set(Bundle.module.localizations)

        #expect(localizations.isSuperset(of: ["en", "tr"]))
    }
}
