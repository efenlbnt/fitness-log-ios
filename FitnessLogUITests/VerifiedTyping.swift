import XCTest

extension XCUIElement {
    /// Klavye odağı olan metin alanına `text`'i karakter karakter yazar; her karakterden sonra alanın değerinin onu
    /// yansımasını bekler. Yük altında (CI) tek seferlik `typeText` tuş vuruşu düşürebiliyordu ("200" yerine "2"): bir
    /// karakter yansımazsa alan temizlenir ve baştan yazılır (en fazla `attempts` deneme). Başarıyı döndürür.
    func typeTextVerified(_ text: String, attempts: Int = 3) -> Bool {
        for _ in 0..<attempts {
            clearTypedText()
            var typed = ""
            var reflected = true
            for character in text {
                typed.append(character)
                typeText(String(character))
                reflected = hasValue(typed)
                if !reflected { break }
            }
            if reflected { return true }
        }
        return false
    }

    /// Alandaki metni (yer tutucu değil) sondan siler; imleç dokunuştan sonra metnin sonundadır.
    private func clearTypedText() {
        guard let current = value as? String, !current.isEmpty, current != placeholderValue else { return }
        typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
    }

    /// Değer hemen `expected` değilse (uygulama yeniden çizerken) kısa süre bekler.
    private func hasValue(_ expected: String) -> Bool {
        if value as? String == expected { return true }
        let predicate = NSPredicate(format: "value == %@", expected)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: 3) == .completed
    }
}
