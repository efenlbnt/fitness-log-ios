import XCTest

/// Geçmiş akışları (spec §7): bitirilen antrenman takvimde ve listede; detayda hacim; detaydan sil → Geçmiş'te
/// "Undo" ile geri al; ekrandan ayrılınca silme kalıcı; detayda düzenle → ad değişikliği. Bellek içi veritabanı boş
/// başlar, antrenmanlar Antrenman sekmesinden kaydedilir. Ekran görüntüleri `docs/media/06-*.png` için ek
/// (attachment) olarak saklanır.
@MainActor
final class HistoryTests: XCTestCase {
    private let app = XCUIApplication()

    /// Uygulamayı İngilizce, bellek içi veritabanıyla açar ve Antrenman sekmesinde başlat ekranını bekler.
    private func launchOnWorkoutTab() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.tabBars.buttons.element(boundBy: 0).tap()  // Antrenman (bkz. LaunchTests)
        XCTAssertTrue(app.buttons["startWorkoutButton"].waitForExistence(timeout: 10))
    }

    func testDeleteFromDetailCanBeUndoneOnlyWhileHistoryIsShown() {
        launchOnWorkoutTab()
        logWorkout("Bench Press", sets: [("60", "8")])
        openHistory()

        // Takvimde bugün işaretli ve satır görünüyor.
        let today = app.buttons["historyCalendar.day.\(Calendar.current.component(.day, from: Date()))"]
        XCTAssertTrue(today.waitForExistence(timeout: 5))
        XCTAssertTrue(today.waitFor(NSPredicate(format: "label CONTAINS 'Today' AND label CONTAINS 'Workout logged'")))
        let rows = app.buttons.matching(identifier: "historyRow")
        XCTAssertTrue(rows.waitForCount(1))
        XCTAssertTrue(rows.element.label.contains("480 kg"), rows.element.label)

        // Detayda hacim; menüden sil → Geçmiş'e dönüş, satır yok, "Undo" geri getirir.
        openDetail(rows.element)
        XCTAssertTrue(app.descendants(matching: .any)["workoutDetail.volume"].waitFor(volumePredicate("480 kg")))
        deleteFromDetail()
        XCTAssertTrue(rows.waitForCount(0))
        XCTAssertTrue(today.waitFor(NSPredicate(format: "NOT (label CONTAINS 'Workout logged')")))
        let undo = app.buttons["undoDelete"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        undo.tap()
        XCTAssertTrue(rows.waitForCount(1))
        XCTAssertTrue(undo.waitForNonExistence(timeout: 5))

        // Tekrar sil → başka sekmeye geç ve geri dön: satır yok, geri al toast'u yok (silme kalıcı).
        openDetail(rows.element)
        deleteFromDetail()
        XCTAssertTrue(rows.waitForCount(0))
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        app.tabBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["startWorkoutButton"].waitForExistence(timeout: 5))
        openHistory()
        XCTAssertFalse(app.descendants(matching: .any)["toastMessage"].exists)
        XCTAssertFalse(undo.exists)
        XCTAssertEqual(rows.count, 0)
        XCTAssertTrue(today.waitFor(NSPredicate(format: "NOT (label CONTAINS 'Workout logged')")))
    }

    func testEditingTheNameShowsInDetailAndHistory() {
        launchOnWorkoutTab()
        logWorkout("Bench Press", sets: [("60", "8")])
        openHistory()
        let rows = app.buttons.matching(identifier: "historyRow")
        XCTAssertTrue(rows.waitForCount(1))

        rename(rows.element, to: "Push Day")
        XCTAssertTrue(rows.element.waitFor(NSPredicate(format: "label BEGINSWITH 'Push Day'")))
    }

    func testHistoryAndDetailScreenshots() {
        launchOnWorkoutTab()
        logWorkout("Bench Press", sets: [("60", "8")])
        logWorkout("Squat", sets: [("100", "5"), ("90", "8")])
        openHistory()
        let rows = app.buttons.matching(identifier: "historyRow")
        XCTAssertTrue(rows.waitForCount(2))
        // Yeniden eskiye: Squat (5 × 100 + 8 × 90 = 1,220 kg), sonra Bench Press (480 kg).
        rename(rows.element(boundBy: 1), to: "Push Day")
        rename(rows.element(boundBy: 0), to: "Leg Day")
        let legDay = NSPredicate(format: "label BEGINSWITH 'Leg Day' AND label CONTAINS '1,220 kg'")
        XCTAssertTrue(rows.element(boundBy: 0).waitFor(legDay), rows.element(boundBy: 0).label)
        let pushDay = NSPredicate(format: "label BEGINSWITH 'Push Day' AND label CONTAINS '480 kg'")
        XCTAssertTrue(rows.element(boundBy: 1).waitFor(pushDay), rows.element(boundBy: 1).label)
        attachScreenshot(named: "06-history")

        openDetail(rows.element(boundBy: 0))
        XCTAssertTrue(app.descendants(matching: .any)["workoutDetail.volume"].waitFor(volumePredicate("1,220 kg")))
        XCTAssertTrue(app.navigationBars.staticTexts["Leg Day"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Squat"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Set 2"].exists)
        attachScreenshot(named: "06-detail")
    }

    // MARK: - Yardımcılar

    /// Başlat ekranından: yeni antrenman → `exercise`'i ekle → her set için ağırlık/tekrar gir ve tamamla → bitir →
    /// başlat ekranına dönüş.
    private func logWorkout(_ exercise: String, sets: [(weight: String, reps: String)]) {
        app.buttons["startWorkoutButton"].tap()
        let addExercises = app.buttons["addExercisesButton"]
        XCTAssertTrue(addExercises.waitForExistence(timeout: 5))
        addExercises.tap()
        selectInPicker(exercise)

        for (index, set) in sets.enumerated() {
            if index > 0 {
                app.buttons["Add set"].tap()
            }
            typeNumber(set.weight, into: element(identifier: #"set\.[0-9]+\.\#(index)\.weight"#))
            typeNumber(set.reps, into: element(identifier: #"set\.[0-9]+\.\#(index)\.reps"#))
            dismissKeyboard()
            let complete = element(identifier: #"set\.[0-9]+\.\#(index)\.complete"#)
            complete.tap()
            XCTAssertTrue(complete.waitFor(NSPredicate(format: "label == 'Undo completion'")))
        }

        app.buttons["finishWorkoutButton"].tap()
        let confirm = app.alerts.buttons["Finish"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(app.buttons["startWorkoutButton"].waitForExistence(timeout: 10))
    }

    /// Geçmiş sekmesine geçer ve takvimi bekler.
    private func openHistory() {
        app.tabBars.buttons.element(boundBy: 2).tap()  // Geçmiş (bkz. LaunchTests)
        XCTAssertTrue(app.descendants(matching: .any)["historyCalendar"].waitForExistence(timeout: 5))
    }

    private func openDetail(_ row: XCUIElement) {
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.buttons["workoutDetail.menu"].waitForExistence(timeout: 5))
    }

    /// Detay menüsünü açıp `identifier`'lı ögeye dokunur.
    private func openMenuItem(_ identifier: String) {
        app.buttons["workoutDetail.menu"].tap()
        let item = app.buttons[identifier]
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        item.tap()
    }

    /// Satırın detayında Düzenle → adı `name` yap → Kaydet → detayda yeni ad → Geçmiş'e geri dön.
    private func rename(_ row: XCUIElement, to name: String) {
        openDetail(row)
        openMenuItem("workoutDetail.edit")
        let field = app.textFields["workoutEdit.name"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(field.tapUntilFocused())
        field.typeText(name)
        app.buttons["workoutEdit.save"].tap()
        XCTAssertTrue(app.navigationBars.staticTexts[name].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["workoutDetail.menu"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()  // Geri: Geçmiş
        XCTAssertTrue(app.descendants(matching: .any)["historyCalendar"].waitForExistence(timeout: 5))
    }

    /// Detaydan sil (onaysız; silmeyi Geçmiş yapar) ve Geçmiş'e dönüşü bekler.
    private func deleteFromDetail() {
        openMenuItem("workoutDetail.delete")
        XCTAssertTrue(app.buttons["workoutDetail.menu"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["historyCalendar"].waitForExistence(timeout: 5))
    }

    /// Hacim satırı `volume`'ü gösteriyor (etiket veya değer olarak).
    private func volumePredicate(_ volume: String) -> NSPredicate {
        NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", volume, volume)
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
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))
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
    fileprivate func waitForCount(_ count: Int, timeout: TimeInterval = 5) -> Bool {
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
    fileprivate func waitFor(_ predicate: NSPredicate, timeout: TimeInterval = 5) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
