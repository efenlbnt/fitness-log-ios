import XCTest

final class LaunchTests: XCTestCase {
    /// Uygulama açılır ve beş sekmenin her biri kendi ekranını gösterir. Sekme düğmeleri sekme çubuğundaki sırasıyla
    /// bulunur: `Tab`'e verilen accessibility identifier iOS'ta düğmeye her zaman aktarılmıyor (CI'da kararsızlık).
    @MainActor
    func testLaunchesAndSwitchesThroughAllTabs() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()

        XCTAssertTrue(app.descendants(matching: .any)["rootView"].waitForExistence(timeout: 10))

        for (index, screenId) in ["workout", "exercises", "history", "progress", "settings"].enumerated() {
            let button = app.tabBars.buttons.element(boundBy: index)
            XCTAssertTrue(button.waitForExistence(timeout: 10), "Tab button \(index) not found")
            button.tap()

            let screen = app.descendants(matching: .any)["\(screenId)Screen"]
            XCTAssertTrue(screen.waitForExistence(timeout: 5), "\(screenId) screen did not appear")
        }
    }
}
