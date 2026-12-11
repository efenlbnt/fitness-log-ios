import XCTest

/// Ayarlar akışları (spec §10): lb seçilince aktif antrenmanda giriş lb'de, kg'a dönüp geri gelince değer kaymaz,
/// geçmişte ve İlerleme'de lb görünür; hatırlatıcı açılınca gün ve saat seçimi; Hakkında ve lisans ekranı. Bellek içi
/// veritabanı ve ayarlar her açılışta sıfırlanır (uiTesting'de hatırlatıcı izni verilmiş görünür, bildirim
/// planlanmaz). Ekran görüntüleri `docs/media/09-*.png` için ek (attachment) olarak saklanır; tema sistemde kalır.
@MainActor
final class SettingsTests: XCTestCase {
    private let app = XCUIApplication()

    /// Uygulamayı İngilizce, bellek içi veritabanıyla açar ve sekme çubuğunu bekler.
    private func launch() {
        continueAfterFailure = false
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons.element(boundBy: 0).waitForExistence(timeout: 10))
    }

    /// 135 lb → kg'da "61.23" → lb'de yine "135"; bitirilen antrenmanın hacmi geçmişte 5 × 135 = "675 lb".
    func testPoundsRoundTripInTheActiveWorkoutAndShowInHistory() {
        launch()
        selectUnit("lb")
        openWorkoutTab()
        let start = app.buttons["startWorkoutButton"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()
        let addExercises = app.buttons["addExercisesButton"]
        XCTAssertTrue(addExercises.waitForExistence(timeout: 5))
        addExercises.tap()
        selectInPicker("Bench Press")

        // Set tablosunun "lb" başlığı erişilebilirlikte gizli (XCUITest göremez): ekran görüntüsünde görünür.
        let weight = element(identifier: #"set\.[0-9]+\.0\.weight"#)
        XCTAssertTrue(weight.waitForExistence(timeout: 5))
        // Birim VoiceOver'a etiketle ulaşır ("Set 1 weight in lb").
        XCTAssertTrue(weight.label.hasSuffix(" lb"), weight.label)
        typeNumber("135", into: weight)
        typeNumber("5", into: element(identifier: #"set\.[0-9]+\.0\.reps"#))
        dismissKeyboard()
        attachScreenshot(named: "09-lb-active")

        selectUnit("kg")
        openWorkoutTab()
        XCTAssertTrue(weight.waitFor(NSPredicate(format: "value == '61.23'")), "\(String(describing: weight.value))")

        selectUnit("lb")
        openWorkoutTab()
        XCTAssertTrue(weight.waitFor(NSPredicate(format: "value == '135'")), "\(String(describing: weight.value))")

        let complete = element(identifier: #"set\.[0-9]+\.0\.complete"#)
        complete.tap()
        XCTAssertTrue(complete.waitFor(NSPredicate(format: "label == 'Undo completion'")))
        app.buttons["finishWorkoutButton"].tap()
        let confirm = app.alerts.buttons["Finish"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 10))

        app.tabBars.buttons.element(boundBy: 2).tap()  // Geçmiş (bkz. LaunchTests)
        let row = app.buttons.matching(identifier: "historyRow").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("675 lb"), row.label)
    }

    func testPoundsShowInProgress() {
        launch()
        generateSampleData()
        selectUnit("lb")
        app.tabBars.buttons.element(boundBy: 3).tap()  // İlerleme (bkz. LaunchTests)
        XCTAssertTrue(anyElement("progressScreen").waitForExistence(timeout: 5))

        let pounds = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH ' lb'"))
        XCTAssertTrue(pounds.firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(anyElement("progress.weeklyVolumeChart").exists)
        attachScreenshot(named: "09-lb-progress")
        XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label ENDSWITH ' kg'")).count, 0)

        let recordRows = app.descendants(matching: .any).matching(identifier: "progress.recordRow")
        scrollTo(recordRows.element(boundBy: 2))
        for index in 0..<3 {
            let label = recordRows.element(boundBy: index).label
            XCTAssertTrue(label.contains(" lb"), label)
        }
    }

    /// Ayarlar'ın üstü; hatırlatıcı açılınca bugün seçili gelir, gün ve saat görünür; Hakkında → lisanslar → metin.
    func testReminderAboutAndLicensesWithScreenshots() {
        launch()
        openSettings()
        XCTAssertTrue(app.buttons["settings.unit.kg"].isSelected)
        XCTAssertTrue(app.buttons["settings.theme.system"].isSelected)
        attachScreenshot(named: "09-settings")

        let reminder = app.switches["settings.reminder.toggle"]
        scrollTo(reminder)
        XCTAssertEqual(reminder.value as? String, "0")
        // Satırın ortası etiket metnine düşer: anahtarın kendisine dokun.
        reminder.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertTrue(reminder.waitFor(NSPredicate(format: "value == '1'")))
        let time = anyElement("settings.reminder.time")
        XCTAssertTrue(time.waitForExistence(timeout: 5))
        let today = Calendar.current.component(.weekday, from: Date())
        XCTAssertEqual(app.switches["settings.reminder.day.\(today)"].value as? String, "1")
        XCTAssertFalse(anyElement("settings.reminder.noDays").exists)
        XCTAssertFalse(app.buttons["settings.reminder.openSettings"].exists)
        scrollTo(time)
        attachScreenshot(named: "09-settings-reminder")

        let licenses = app.buttons["settings.about.licenses"]
        scrollTo(licenses)
        let version = anyElement("settings.about.version")
        XCTAssertTrue(version.exists)
        XCTAssertTrue(version.label.hasPrefix("Version"), version.label)
        XCTAssertTrue(anyElement("settings.about.github").exists)
        licenses.tap()
        XCTAssertTrue(anyElement("licensesScreen").waitForExistence(timeout: 5))
        let grdb = app.buttons["licenses.package.GRDB.swift"]
        XCTAssertTrue(grdb.waitForExistence(timeout: 5))
        attachScreenshot(named: "09-licenses")

        grdb.tap()
        let text = anyElement("licenses.text")
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        XCTAssertTrue(text.label.contains("Permission is hereby granted"), text.label)
    }

    // MARK: - Yardımcılar

    private func anyElement(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }

    private func openSettings() {
        app.tabBars.buttons.element(boundBy: 4).tap()  // Ayarlar (bkz. LaunchTests)
        XCTAssertTrue(anyElement("settingsScreen").waitForExistence(timeout: 5))
    }

    /// Antrenman sekmesi; devam eden antrenman varsa aktif antrenman ekranı açılır.
    private func openWorkoutTab() {
        app.tabBars.buttons.element(boundBy: 0).tap()  // Antrenman (bkz. LaunchTests)
    }

    /// Ayarlar → Birimler'de `unit` ("kg" / "lb") segmenti; seçili olana kadar bekler.
    private func selectUnit(_ unit: String) {
        openSettings()
        let segment = app.buttons["settings.unit.\(unit)"]
        scrollTo(segment, towardsTop: true)
        segment.tap()
        XCTAssertTrue(segment.waitFor(NSPredicate(format: "isSelected == true")), unit)
    }

    /// Ayarlar → Generate sample data → onay → sonuç mesajı.
    private func generateSampleData() {
        openSettings()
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

    /// `element` görünür ve dokunulabilir olana kadar listeyi kaydırır (en fazla 8 kez); `towardsTop` ise listenin
    /// başına doğru.
    private func scrollTo(_ element: XCUIElement, towardsTop: Bool = false) {
        for _ in 0..<8 where !(element.exists && element.isHittable) {
            if towardsTop { app.swipeDown() } else { app.swipeUp() }
        }
        XCTAssertTrue(element.exists && element.isHittable, "\(element) not reached by scrolling")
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
