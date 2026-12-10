import Domain
import Foundation
import SwiftUI

/// Geçmiş ve detayın ortak metinleri.
enum HistoryFormat {
    /// "1 sa. 5 dk." / "1 hr, 5 min" veya "45 dk."; tam dakikaya aşağı yuvarlanır (Android ile aynı).
    static func duration(_ interval: TimeInterval, locale: Locale) -> String {
        let minutes = max(Int(interval / 60), 0)
        return Duration.seconds(minutes * 60)
            .formatted(.units(allowed: [.hours, .minutes], width: .abbreviated).locale(locale))
    }

    /// "4.250 kg" / "4,250 kg": tam sayıya yuvarlanmış (yarım yukarı), locale'e göre gruplanmış.
    static func volume(_ volumeKg: Double, locale: Locale) -> String {
        let rounded = Int(volumeKg.rounded())
        return String(
            localized: "history.volume \(rounded.formatted(.number.locale(locale)))", bundle: .module,
            locale: locale)
    }

    /// Adsız antrenmanın varsayılan başlığı.
    static func title(_ name: String?) -> Text {
        name.map { Text(verbatim: $0) } ?? Text("history.defaultName", bundle: .module)
    }
}
