import XCTest

/// İlerleme ve rekor akışları (spec §8): boş veriyle boş durum; Ayarlar'daki debug "Generate sample data" ile özet
/// kartları, haftalık hacim ve 1RM grafikleri, rekorlar ve aralık seçimi; 1RM rekoru kıran antrenman bitince kutlama
/// sheet'i ve rozetler, kapatınca "Workout saved"; rekor yoksa kutlama yok. Bellek içi veritabanı boş başlar. Ekran
/// görüntüleri `docs/media/07-*.png` için ek (attachment) olarak saklanır.
@MainActor
final class ProgressTests: XCTestCase {
    private let app = XCUIApplication()

    /// Uygulamayı İngilizce, bellek içi veritabanıyla açar ve sekme çubuğunu bekler.
    private func launch() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons.element(boundBy: 0).waitForExistence(timeout: 10))
    }

    func testEmptyDataShowsTheEmptyState() {
        launch()
        openProgress()

        XCTAssertTrue(anyElement("progress.emptyState").waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["No progress yet"].exists)
        XCTAssertFalse(anyElement("progress.weeklyVolumeChart").exists)
        XCTAssertFalse(anyElement("progress.oneRepMaxChart").exists)
    }

    func testSampleDataFillsSummaryChartsRecordsAndRangeCanChange() {
        launch()
        generateSampleData()
        openProgress()

        for card in ["workouts", "volume", "streak"] {
            XCTAssertTrue(anyElement("progress.summary.\(card)").waitForExistence(timeout: 5), card)
        }
        XCTAssertTrue(anyElement("progress.weeklyVolumeChart").exists)
        XCTAssertFalse(anyElement("progress.emptyState").exists)

        scrollTo(anyElement("progress.oneRepMaxChart"))
        let threeMonths = rangeSegment("progress.range.threeMonths")
        let month = rangeSegment("progress.range.month")
        XCTAssertTrue(threeMonths.isSelected)
        month.tap()
        XCTAssertTrue(month.waitFor(NSPredicate(format: "isSelected == true")))
        XCTAssertFalse(threeMonths.isSelected)
        // Örnek veride son ayda da antrenman var: grafik boş mesaja dönmez.
        XCTAssertTrue(anyElement("progress.oneRepMaxChart").waitForExistence(timeout: 5))
        rangeSegment("progress.range.all").tap()
        XCTAssertTrue(rangeSegment("progress.range.all").waitFor(NSPredicate(format: "isSelected == true")))

        let recordRows = app.descendants(matching: .any).matching(identifier: "progress.recordRow")
        scrollTo(recordRows.element(boundBy: 2))
        XCTAssertTrue(anyElement("progress.records").exists)
        XCTAssertEqual(recordRows.count, 3)
    }

    func testOneRepMaxRecordShowsCelebrationThenSavedMessage() {
        launch()
        generateSampleData()
        openWorkoutTab()
        // Örnek verideki Bench Press en fazla 80 kg × 8: 200 kg × 5 üç rekoru da kırar.
        logWorkout("Bench Press", weight: "200", reps: "5")

        let celebration = anyElement("recordCelebration")
        XCTAssertTrue(celebration.waitForExistence(timeout: 10))
        let badges = app.descendants(matching: .any).matching(identifier: "recordCelebration.badge")
        XCTAssertTrue(badges.firstMatch.waitForExistence(timeout: 5))
        // Konfeti 2.5 sn sürer: görüntü sorgulardan önce alınır.
        attachScreenshot(named: "07-celebration")
        XCTAssertGreaterThanOrEqual(badges.count, 1)
        XCTAssertTrue(badges.firstMatch.label.contains("Bench Press"), badges.firstMatch.label)
        // Mesaj kutlama kapanana kadar bekler.
        XCTAssertFalse(app.staticTexts["Workout saved"].exists)

        app.buttons["recordCelebration.close"].tap()
        XCTAssertTrue(celebration.waitForNonExistence(timeout: 5))
        XCTAssertTrue(anyElement("toastMessage").waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Workout saved"].exists)
    }

    func testFinishWithoutOneRepMaxRecordShowsSavedMessageWithoutCelebration() {
        launch()
        openWorkoutTab()
        // Hiç önceki antrenman yok: ilk kez yapılan egzersiz rekor değildir.
        logWorkout("Bench Press", weight: "60", reps: "8")

        XCTAssertTrue(anyElement("toastMessage").waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Workout saved"].exists)
        XCTAssertFalse(anyElement("recordCelebration").exists)
    }

    func testProgressScreenshots() {
        launch()
        generateSampleData()
        openProgress()
        XCTAssertTrue(anyElement("progress.weeklyVolumeChart").waitForExistence(timeout: 5))
        XCTAssertTrue(anyElement("progress.summary.streak").exists)
        attachScreenshot(named: "07-progress")

        let recordRows = app.descendants(matching: .any).matching(identifier: "progress.recordRow")
        scrollTo(recordRows.element(boundBy: 2))
        XCTAssertTrue(anyElement("progress.oneRepMaxChart").isHittable)
        attachScreenshot(named: "07-records")
    }

    // MARK: - Yardımcılar

    private func anyElement(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }

    private func openProgress() {
        app.tabBars.buttons.element(boundBy: 3).tap()  // İlerleme (bkz. LaunchTests)
        XCTAssertTrue(anyElement("progressScreen").waitForExistence(timeout: 5))
    }

    private func openWorkoutTab() {
        app.tabBars.buttons.element(boundBy: 0).tap()  // Antrenman (bkz. LaunchTests)
        XCTAssertTrue(app.buttons["startWorkoutButton"].waitForExistence(timeout: 10))
    }

    /// Ayarlar → Generate sample data → onay → sonuç mesajı.
    private func generateSampleData() {
        app.tabBars.buttons.element(boundBy: 4).tap()  // Ayarlar (bkz. LaunchTests)
        XCTAssertTrue(anyElement("settingsScreen").waitForExistence(timeout: 5))
        // "Geliştirici" bölümü listenin en altında.
        let generate = app.buttons["settings.generateSampleData"]
        scrollTo(generate)
        generate.tap()
        // Onay diyaloğundaki düğme erişilebilirlik ağacında iki kez görünüyor: ilki.
        let confirm = app.buttons["settings.generateSampleData.confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        // Yük altında diyalog açılırken dokunuş kaybolabiliyor: diyalog kapanmadıysa ve düğme hâlâ dokunulabilirse bir
        // kez daha dokun (kapanmakta olan düğmeye ikinci dokunuş "not hittable" verir).
        if !confirm.waitForNonExistence(timeout: 5), confirm.isHittable { confirm.tap() }
        // Üretim yük altında (CI) uzayabiliyor; mesaj (3 sn'lik toast) üretim bitince çıkar.
        let written = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Sample data written'"))
        XCTAssertTrue(written.firstMatch.waitForExistence(timeout: 30))
    }

    /// 1RM aralık segmenti (segment düğmesi kendi tanımlayıcısını taşır).
    private func rangeSegment(_ identifier: String) -> XCUIElement {
        let segment = app.buttons[identifier]
        XCTAssertTrue(segment.waitForExistence(timeout: 5), identifier)
        return segment
    }

    /// `element` görünür ve dokunulabilir olana kadar listeyi yukarı kaydırır (en fazla 8 kez).
    private func scrollTo(_ element: XCUIElement) {
        for _ in 0..<8 where !(element.exists && element.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(element.exists && element.isHittable, "\(element) not reached by scrolling")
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
        dismissKeyboard()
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
