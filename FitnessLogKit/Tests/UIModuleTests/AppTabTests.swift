import Foundation
import Testing

@testable import UI

struct AppTabTests {
    @Test func tabsFollowSpecOrder() {
        #expect(AppTab.allCases == [.workout, .exercises, .history, .progress, .settings])
    }

    @Test(arguments: ["en", "tr"])
    func everyTabTitleIsTranslated(language: String) throws {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))

        for tab in AppTab.allCases {
            let value = bundle.localizedString(forKey: tab.titleKey, value: nil, table: nil)
            #expect(value != tab.titleKey, "\(tab) has no \(language) title")
        }
    }
}
