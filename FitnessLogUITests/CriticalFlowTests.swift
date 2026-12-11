import XCTest

/// Uçtan uca kritik akış (spec §5, §7, §8): antrenman kaydet → Geçmiş detayında setler → aynı egzersizde daha ağır
/// ikinci antrenman → bitirince 1RM rekor kutlaması → İlerleme'de rekor satırı. Parçaları ayrı ayrı doğrulayan
/// testler (`ActiveWorkoutTests`, `HistoryTests`, `ProgressTests`) var; bu test aynı veritabanı üzerinden birlikte
/// çalıştıklarını doğrular. CI süresi için sekme gidiş-dönüşü ve bekleme en azda tutulur.
@MainActor
final class CriticalFlowTests: XCTestCase {
    private let app = XCUIApplication()

    func testLogWorkoutSeeItInHistoryThenBeatItAndSeeTheRecordInProgress() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        // Antrenman açılıştaki sekme.
        XCTAssertTrue(app.buttons["startWorkoutButton"].waitForExistence(timeout: 10))

        // 1. antrenman: 60 kg × 8 (tahmini 1RM 76 kg). İlk kez yapılan egzersiz rekor sayılmaz.
        logWorkout("Bench Press", weight: "60", reps: "8")
        XCTAssertTrue(anyElement("toastMessage").waitForExistence(timeout: 10))

        // Geçmiş: tek satır, detayda egzersiz ve set değerleri.
        app.tabBars.buttons.element(boundBy: 2).tap()  // Geçmiş (bkz. LaunchTests)
        let row = app.buttons.matching(identifier: "historyRow").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.staticTexts["Bench Press"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Set 1"].exists)
        XCTAssertTrue(app.staticTexts["60 kg × 8"].exists)

        // 2. antrenman: 90 kg × 5 (Epley: 90 × (1 + 5/30) = 105 kg) → 1RM rekoru → kutlama.
        app.tabBars.buttons.element(boundBy: 0).tap()  // Antrenman
        XCTAssertTrue(app.buttons["startWorkoutButton"].waitForExistence(timeout: 5))
        logWorkout("Bench Press", weight: "90", reps: "5")
        let celebration = anyElement("recordCelebration")
        XCTAssertTrue(celebration.waitForExistence(timeout: 10))
        let badge = app.descendants(matching: .any).matching(identifier: "recordCelebration.badge").firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 5))
        XCTAssertTrue(badge.label.contains("Bench Press"), badge.label)
        app.buttons["recordCelebration.close"].tap()
        XCTAssertTrue(celebration.waitForNonExistence(timeout: 5))

        // İlerleme: Bench Press'in tahmini 1RM rekoru 105 kg.
        app.tabBars.buttons.element(boundBy: 3).tap()  // İlerleme
        XCTAssertTrue(anyElement("progressScreen").waitForExistence(timeout: 5))
        let oneRepMax = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'progress.recordRow' AND label BEGINSWITH 'Est. 1RM'"))
            .firstMatch
        scrollTo(oneRepMax)
        XCTAssertTrue(oneRepMax.label.contains("105 kg"), oneRepMax.label)
    }

    // MARK: - Yardımcılar (HistoryTests / ProgressTests ile aynı desen)

    private func anyElement(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }

    /// Başlat ekranından: yeni antrenman → `exercise`'i ekle → tek set gir ve tamamla → bitir → onayla.
    private func logWorkout(_ exercise: String, weight: String, reps: String) {
        app.buttons["startWorkoutButton"].tap()
        let addExercises = app.buttons["addExercisesButton"]
        XCTAssertTrue(addExercises.waitForExistence(timeout: 5))
        addExercises.tap()
        selectInPicker(exercise)

        typeNumber(weight, into: element(identifier: #"set\.[0-9]+\.0\.weight"#))
        typeNumber(reps, into: element(identifier: #"set\.[0-9]+\.0\.reps"#))
        let keyboardDone = app.toolbars.buttons["Done"]
        XCTAssertTrue(keyboardDone.waitForExistence(timeout: 5))
        keyboardDone.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        let complete = element(identifier: #"set\.[0-9]+\.0\.complete"#)
        complete.tap()
        XCTAssertTrue(complete.waitFor(NSPredicate(format: "label == 'Undo completion'")))

        app.buttons["finishWorkoutButton"].tap()
        let confirm = app.alerts.buttons["Finish"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
    }

    /// Açık egzersiz seçicide `name`'i arar, seçer ve ekler.
    private func selectInPicker(_ name: String) {
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertTrue(search.tapUntilFocused())
        search.typeText(name)
        let row = element(identifier: #"exercisePicker\.row\.[0-9]+"#, labelPrefix: name)
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        // Arama açıkken gezinme çubuğu gizli: aramayı kapat (seçim korunur) ve ekle.
        app.buttons["close"].firstMatch.tap()
        let done = app.buttons["exercisePicker.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))
    }

    private func typeNumber(_ text: String, into field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(field.tapUntilFocused())
        XCTAssertTrue(field.typeTextVerified(text), "typed \(text), field shows \(String(describing: field.value))")
    }

    /// `element` görünür ve dokunulabilir olana kadar listeyi yukarı kaydırır (en fazla 8 kez).
    private func scrollTo(_ element: XCUIElement) {
        for _ in 0..<8 where !(element.exists && element.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(element.exists && element.isHittable, "\(element) not reached by scrolling")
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
    fileprivate func waitFor(_ predicate: NSPredicate, timeout: TimeInterval = 5) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
