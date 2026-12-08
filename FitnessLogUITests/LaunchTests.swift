import XCTest

final class LaunchTests: XCTestCase {
    @MainActor
    func testAppLaunchesAndShowsRootView() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()

        XCTAssertTrue(app.descendants(matching: .any)["rootView"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testSwitchesThroughAllTabs() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()

        for tab in ["workout", "exercises", "history", "progress", "settings"] {
            let button = app.buttons["tab.\(tab)"]
            XCTAssertTrue(button.waitForExistence(timeout: 10), "Tab button \(tab) not found")
            button.tap()

            let screen = app.descendants(matching: .any)["\(tab)Screen"]
            XCTAssertTrue(screen.waitForExistence(timeout: 5), "\(tab) screen did not appear")
        }
    }
}
