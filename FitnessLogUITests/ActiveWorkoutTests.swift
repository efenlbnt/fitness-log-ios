import XCTest

/// Aktif antrenman kritik akışı: başlat → egzersiz ekle → ağırlık/tekrar gir → set tamamla → bitir → başlat
/// ekranına dönüş. Ekran görüntüleri `docs/media/04-*.png` için ek (attachment) olarak saklanır.
@MainActor
final class ActiveWorkoutTests: XCTestCase {
    private let app = XCUIApplication()

    func testStartLogSetAndFinishWorkout() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.tabBars.buttons.element(boundBy: 0).tap()  // Antrenman (bkz. LaunchTests)

        let start = app.buttons["startWorkoutButton"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        attachScreenshot(named: "04-start")
        start.tap()

        // Egzersiz ekle: Bench Press.
        let addExercises = app.buttons["addExercisesButton"]
        XCTAssertTrue(addExercises.waitForExistence(timeout: 5))
        addExercises.tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Bench Press")
        let benchPress = element(identifier: #"exercisePicker\.row\.[0-9]+"#, labelPrefix: "Bench Press")
        XCTAssertTrue(benchPress.waitForExistence(timeout: 5))
        benchPress.tap()
        attachScreenshot(named: "04-picker")
        // Arama açıkken gezinme çubuğu gizli: aramayı kapat (seçim korunur) ve ekle.
        app.buttons["close"].firstMatch.tap()
        let done = app.buttons["exercisePicker.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertEqual(done.label, "Add (1)")
        done.tap()

        // Ağırlık: üçüncü ondalık reddedilir; tekrar: hızlı yazımda tuş kaybolmaz.
        let weight = element(identifier: #"set\.[0-9]+\.0\.weight"#)
        XCTAssertTrue(weight.waitForExistence(timeout: 5))
        weight.tap()
        weight.typeText("82.555")
        XCTAssertEqual(weight.value as? String, "82.55")
        let reps = element(identifier: #"set\.[0-9]+\.0\.reps"#)
        reps.tap()
        reps.typeText("12")
        XCTAssertEqual(reps.value as? String, "12")

        // Sayı klavyesi "Done" ile kapanır.
        let keyboardDone = app.toolbars.buttons["Done"]
        XCTAssertTrue(keyboardDone.waitForExistence(timeout: 5))
        keyboardDone.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.keyboards.count, 0)

        // Set tamamla.
        let complete = element(identifier: #"set\.[0-9]+\.0\.complete"#)
        complete.tap()
        XCTAssertTrue(complete.waitForLabel("Undo completion", timeout: 5))
        attachScreenshot(named: "04-active")

        // Bitir → onay → başlat ekranı ve "Workout saved".
        app.buttons["finishWorkoutButton"].tap()
        let confirm = app.alerts.buttons["Finish"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["toastMessage"].waitForExistence(timeout: 5))
    }

    /// Tanımlayıcısı `identifier` düzenli ifadesine (ve verilirse etiketi `labelPrefix`'e) uyan ilk öğe.
    private func element(identifier: String, labelPrefix: String? = nil) -> XCUIElement {
        var format = "identifier MATCHES %@"
        var arguments: [Any] = [identifier]
        if let labelPrefix {
            format += " AND label BEGINSWITH %@"
            arguments.append(labelPrefix)
        }
        return app.descendants(matching: .any)
            .matching(NSPredicate(format: format, argumentArray: arguments))
            .firstMatch
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

extension XCUIElement {
    /// Etiket `label` olana kadar bekler.
    fileprivate func waitForLabel(_ label: String, timeout: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", label), object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
