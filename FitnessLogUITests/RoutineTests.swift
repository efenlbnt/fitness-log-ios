import XCTest

/// Rutin akışları: rutin oluştur → kartından başlat (ad, egzersiz sırası, set sayısı, hedef tekrar ipucu);
/// kaydedilmemiş değişiklik onayı; bitmiş antrenmanı "Rutin olarak kaydet". Ekran görüntüleri `docs/media/05-*.png`
/// için ek (attachment) olarak saklanır. Sıralama (sürükle-bırak / VoiceOver eylemleri)
/// `RoutineEditorViewModelTests`'te.
@MainActor
final class RoutineTests: XCTestCase {
    private let app = XCUIApplication()

    /// Uygulamayı İngilizce, bellek içi veritabanıyla açar ve Antrenman sekmesinde başlat ekranını bekler.
    private func launchOnWorkoutTab() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.tabBars.buttons.element(boundBy: 0).tap()  // Antrenman (bkz. LaunchTests)
        XCTAssertTrue(app.buttons["startWorkoutButton"].waitForExistence(timeout: 10))
    }

    func testCreateRoutinesAndStartWorkoutFromOne() {
        launchOnWorkoutTab()

        // "Leg Day": tekrar alanına yazıp hemen Kaydet'e basılır; değer kaybolmamalı.
        openNewRoutineEditor()
        typeName("Leg Day", into: "routineEditor.name")
        pickExercise("Squat")
        typeNumber("5", into: textField("routineEditor.reps", index: 0))
        app.buttons["routineEditor.save"].tap()
        XCTAssertTrue(startRoutineButton("Leg Day").waitForExistence(timeout: 5))
        card("Leg Day").tap()
        let legReps = textField("routineEditor.reps", index: 0)
        XCTAssertTrue(legReps.waitForExistence(timeout: 5))
        XCTAssertEqual(legReps.value as? String, "5")
        app.buttons["routineEditor.close"].tap()  // Değişiklik yok: onaysız kapanır.

        // "Push Day": Push-Up 4 × 8, 60 sn + Bench Press × 10.
        XCTAssertTrue(app.buttons["newRoutineButton"].waitForExistence(timeout: 5))
        openNewRoutineEditor()
        typeName("Push Day", into: "routineEditor.name")
        pickExercise("Push-Up")
        pickExercise("Bench Press")
        let names = app.staticTexts.matching(identifier: "routineEditor.exerciseName")
        XCTAssertTrue(names.waitForCount(2, timeout: 5))
        XCTAssertEqual(names.element(boundBy: 0).label, "Push-Up")
        XCTAssertEqual(names.element(boundBy: 1).label, "Bench Press")
        let increment = app.buttons.matching(identifier: "routineEditor.targetSets-Increment").element(boundBy: 0)
        XCTAssertTrue(increment.waitForExistence(timeout: 5))
        increment.tap()
        let pushUpSets = app.steppers.matching(identifier: "routineEditor.targetSets").element(boundBy: 0)
        XCTAssertTrue(pushUpSets.waitFor(NSPredicate(format: "value == '4'"), timeout: 5))
        typeNumber("10", into: textField("routineEditor.reps", index: 1))
        dismissKeyboard()
        typeNumber("60", into: textField("routineEditor.rest", index: 0))
        dismissKeyboard()
        typeNumber("8", into: textField("routineEditor.reps", index: 0))
        dismissKeyboard()
        attachScreenshot(named: "05-editor")
        app.buttons["routineEditor.save"].tap()

        // İki kart da başlat ekranında.
        let startPushDay = startRoutineButton("Push Day")
        XCTAssertTrue(startPushDay.waitForExistence(timeout: 5))
        XCTAssertTrue(startRoutineButton("Leg Day").exists)
        attachScreenshot(named: "05-routines")

        startPushDay.tap()
        assertPushDayWorkout()
    }

    /// "Push Day"den başlatılan antrenman: ad, egzersiz sırası, set sayısı ve hedef tekrar ipucu.
    private func assertPushDayWorkout() {
        XCTAssertTrue(app.buttons["finishWorkoutButton"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.navigationBars.staticTexts["Push Day"].waitForExistence(timeout: 5))
        let pushUpHeader = app.staticTexts["Push-Up"]
        let benchHeader = app.staticTexts["Bench Press"]
        XCTAssertTrue(pushUpHeader.waitForExistence(timeout: 5))
        XCTAssertTrue(benchHeader.waitForExistence(timeout: 5))
        XCTAssertLessThan(pushUpHeader.frame.minY, benchHeader.frame.minY)

        let firstSets = app.textFields.matching(NSPredicate(format: "identifier MATCHES %@", #"set\.[0-9]+\.0\.reps"#))
        XCTAssertTrue(firstSets.waitForCount(2, timeout: 5))
        let (pushUpFirst, benchFirst) = sortedByY(firstSets.element(boundBy: 0), firstSets.element(boundBy: 1))
        XCTAssertEqual(benchFirst.placeholderValue, "10")
        let pushUpPrefix = pushUpFirst.identifier.replacingOccurrences(of: ".0.reps", with: "")
        let pushUpPattern = NSRegularExpression.escapedPattern(for: pushUpPrefix) + #"\.[0-9]+\.reps"#
        let pushUpReps = app.textFields.matching(NSPredicate(format: "identifier MATCHES %@", pushUpPattern))
        XCTAssertTrue(pushUpReps.waitForCount(4, timeout: 5))
        for index in 0..<4 {
            XCTAssertEqual(pushUpReps.element(boundBy: index).placeholderValue, "8", "Push-Up set \(index + 1) hint")
        }
    }

    func testClosingWithUnsavedChangesAsksFirst() {
        launchOnWorkoutTab()
        openNewRoutineEditor()
        typeName("Pull Day", into: "routineEditor.name")

        app.buttons["routineEditor.close"].tap()
        let keepEditing = app.alerts.buttons["Keep editing"]
        XCTAssertTrue(keepEditing.waitForExistence(timeout: 5))
        keepEditing.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.textFields["routineEditor.name"].value as? String, "Pull Day")

        app.buttons["routineEditor.close"].tap()
        let discard = app.alerts.buttons["Discard"]
        XCTAssertTrue(discard.waitForExistence(timeout: 5))
        discard.tap()
        XCTAssertTrue(app.buttons["newRoutineButton"].waitForExistence(timeout: 5))
        XCTAssertFalse(startRoutineButton("Pull Day").exists)
    }

    func testSaveFinishedWorkoutAsRoutine() {
        launchOnWorkoutTab()
        app.buttons["startWorkoutButton"].tap()
        let addExercises = app.buttons["addExercisesButton"]
        XCTAssertTrue(addExercises.waitForExistence(timeout: 5))
        addExercises.tap()
        selectInPicker("Bench Press")

        let weight = element(identifier: #"set\.[0-9]+\.0\.weight"#)
        XCTAssertTrue(weight.waitForExistence(timeout: 5))
        typeNumber("60", into: weight)
        typeNumber("8", into: element(identifier: #"set\.[0-9]+\.0\.reps"#))
        dismissKeyboard()
        let complete = element(identifier: #"set\.[0-9]+\.0\.complete"#)
        complete.tap()
        XCTAssertTrue(complete.waitForLabel("Undo completion", timeout: 5))

        app.buttons["finishWorkoutButton"].tap()
        let confirm = app.alerts.buttons["Finish"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()

        let saveAsRoutine = app.buttons["saveAsRoutine"]
        XCTAssertTrue(saveAsRoutine.waitForExistence(timeout: 5))
        saveAsRoutine.tap()
        typeName("Bench Only", into: "routineNameSheet.name", submit: false)
        app.buttons["routineNameSheet.save"].tap()

        XCTAssertTrue(startRoutineButton("Bench Only").waitForExistence(timeout: 5))
        XCTAssertTrue(card("Bench Only").exists)
    }

    // MARK: - Yardımcılar

    private func openNewRoutineEditor() {
        app.buttons["newRoutineButton"].tap()
        XCTAssertTrue(app.textFields["routineEditor.name"].waitForExistence(timeout: 5))
    }

    /// Ad alanına dokunur, klavye odağını bekler ve yazar; `submit` ise "return"e basar (editörde klavyeyi kapatır,
    /// ad sheet'inde kaydeder).
    private func typeName(_ name: String, into identifier: String, submit: Bool = true) {
        let field = app.textFields[identifier]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(field.tapUntilFocused())
        field.typeText(submit ? name + "\n" : name)
    }

    private func typeNumber(_ text: String, into field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(field.tapUntilFocused())
        XCTAssertTrue(field.typeTextVerified(text), "typed \(text), field shows \(String(describing: field.value))")
    }

    /// Sayı klavyesindeki "Done" ile klavyeyi kapatır.
    private func dismissKeyboard() {
        let done = app.toolbars.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
    }

    /// Editörde "Add exercise" → seçicide `name`'i seç → ekle.
    private func pickExercise(_ name: String) {
        let add = app.buttons["routineEditor.addExercise"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        selectInPicker(name)
    }

    /// Açık egzersiz seçicide `name`'i arar, seçer ve "Add (1)" ile ekler.
    private func selectInPicker(_ name: String) {
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText(name)
        let row = element(identifier: #"exercisePicker\.row\.[0-9]+"#, labelPrefix: name)
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        // Arama açıkken gezinme çubuğu gizli: aramayı kapat (seçim korunur) ve ekle.
        app.buttons["close"].firstMatch.tap()
        let done = app.buttons["exercisePicker.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertEqual(done.label, "Add (1)")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))
    }

    private func textField(_ identifier: String, index: Int) -> XCUIElement {
        app.textFields.matching(identifier: identifier).element(boundBy: index)
    }

    private func startRoutineButton(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == 'startRoutine' AND label == %@", "Start \(name)"))
            .firstMatch
    }

    private func card(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == 'routineCard' AND label BEGINSWITH %@", name))
            .firstMatch
    }

    private func sortedByY(_ first: XCUIElement, _ second: XCUIElement) -> (XCUIElement, XCUIElement) {
        first.frame.minY <= second.frame.minY ? (first, second) : (second, first)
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

extension XCUIElementQuery {
    /// Eşleşen öğe sayısı `count` olana kadar bekler.
    fileprivate func waitForCount(_ count: Int, timeout: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "count == %d", count), object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}

extension XCUIElement {
    /// Dokunur ve klavye odağını bekler; yavaş makinede (CI) ilk dokunuş odak vermezse bir kez daha dokunur.
    fileprivate func tapUntilFocused() -> Bool {
        let focused = NSPredicate(format: "hasKeyboardFocus == true")
        tap()
        if waitFor(focused, timeout: 5) { return true }
        tap()
        return waitFor(focused, timeout: 5)
    }

    /// `predicate` sağlanana kadar bekler.
    fileprivate func waitFor(_ predicate: NSPredicate, timeout: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Etiket `label` olana kadar bekler.
    fileprivate func waitForLabel(_ label: String, timeout: TimeInterval) -> Bool {
        waitFor(NSPredicate(format: "label == %@", label), timeout: timeout)
    }
}
