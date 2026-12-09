import XCTest

/// Egzersiz kütüphanesi uçtan uca akışları: hazır liste, arama + filtre; özel egzersiz ekle (50 karakter sınırı)
/// ve sil. Ekran görüntüleri `docs/media/03-*.png` için ek (attachment) olarak saklanır.
@MainActor
final class ExerciseLibraryTests: XCTestCase {
    private let app = XCUIApplication()

    /// Uygulamayı İngilizce, bellek içi veritabanıyla açar ve Egzersizler sekmesine geçer.
    private func launchOnExercisesTab() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.tabBars.buttons.element(boundBy: 1).tap()  // Egzersizler (bkz. LaunchTests)
    }

    func testSeededLibrarySearchAndFilter() {
        launchOnExercisesTab()
        // Hazır egzersizler yüklü.
        XCTAssertTrue(app.staticTexts["Bench Press"].waitForExistence(timeout: 10))
        attachScreenshot(named: "03-library")

        // Arama + kas grubu filtresi birlikte.
        let search = app.searchFields.firstMatch
        search.tap()
        search.typeText("press")
        app.buttons["muscleFilter.SHOULDERS"].tap()
        XCTAssertTrue(app.staticTexts["Overhead Press"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Bench Press"].exists)
        attachScreenshot(named: "03-search-filter")
    }

    func testAddAndDeleteCustomExercise() {
        launchOnExercisesTab()
        // Özel egzersiz ekle; 50 karakterden uzun ad kaydederken reddedilir.
        app.buttons["addExerciseButton"].tap()
        let name = app.textFields["exerciseEditor.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText(String(repeating: "x", count: 55))
        app.buttons["exerciseEditor.save"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["exerciseEditor.nameError"].waitForExistence(timeout: 5))
        name.clearText()
        name.typeText("Landmine Press")
        choose("Shoulders", in: "Muscle group")
        choose("Barbell", in: "Equipment")
        attachScreenshot(named: "03-editor")
        app.buttons["exerciseEditor.save"].tap()

        // Liste uzun ve tembel yüklenir: yeni satırı aramayla görünür kıl (klavye kapanır, bildirim görünür).
        let search = app.searchFields.firstMatch
        search.tap()
        search.typeText("Landmine\n")
        let row = app.staticTexts["Landmine Press"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))

        // Kullanılmayan özel egzersiz onayla silinir.
        row.swipeLeft()
        app.buttons["Delete"].firstMatch.tap()
        app.sheets.buttons["Delete"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["toastMessage"].waitForExistence(timeout: 5))
        XCTAssertFalse(row.waitForExistence(timeout: 2))
    }

    private func choose(_ option: String, in pickerLabel: String) {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", pickerLabel)).firstMatch.tap()
        app.buttons[option].firstMatch.tap()
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

extension XCUIElement {
    fileprivate func clearText() {
        guard let value = value as? String, !value.isEmpty else { return }
        typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: value.count))
    }
}
