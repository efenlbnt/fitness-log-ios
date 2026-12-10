import SwiftUI

#if canImport(UIKit)
    import UIKit
#elseif canImport(AppKit)
    import AppKit
#endif

/// Fitness Log renk paleti: açıkta turuncu vurgu + sıcak nötr zemin, koyuda turuncu vurgu + kömür zemin.
///
/// Değerler Android v1.0.0 `ui/theme/Color.kt` dosyasından birebir alınmıştır
/// (`primary` → `accent`, `background` → `background`). Yalnızca kullanılan renkler tanımlıdır;
/// metin ve ayırıcılar için sistem semantik renkleri (`.primary`, `.secondary`) kullanılır.
public enum Palette {
    /// Android `PrimaryLight` / `PrimaryDark`.
    public static let accent = Color(light: 0xA04100, dark: 0xFFB594)
    /// Android `OnPrimaryLight` / `OnPrimaryDark`: `accent` zemin üzerindeki metin (her iki modda ≥ 4,5:1).
    public static let onAccent = Color(light: 0xFFFFFF, dark: 0x561F00)
    /// Android `BackgroundLight` / `BackgroundDark`.
    public static let background = Color(light: 0xFBF8F6, dark: 0x141312)
}

extension Color {
    /// Görünüm moduna (açık/koyu) göre çözümlenen renk; `0xRRGGBB` biçiminde değer alır.
    init(light: UInt32, dark: UInt32) {
        #if canImport(UIKit)
            self.init(
                uiColor: UIColor { traits in
                    UIColor(rgb: traits.userInterfaceStyle == .dark ? dark : light)
                }
            )
        #else
            self.init(
                nsColor: NSColor(name: nil) { appearance in
                    let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                    return NSColor(rgb: isDark ? dark : light)
                }
            )
        #endif
    }
}

#if canImport(UIKit)
    extension UIColor {
        fileprivate convenience init(rgb: UInt32) {
            self.init(
                red: CGFloat((rgb >> 16) & 0xFF) / 255,
                green: CGFloat((rgb >> 8) & 0xFF) / 255,
                blue: CGFloat(rgb & 0xFF) / 255,
                alpha: 1
            )
        }
    }
#else
    extension NSColor {
        fileprivate convenience init(rgb: UInt32) {
            self.init(
                srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255,
                green: CGFloat((rgb >> 8) & 0xFF) / 255,
                blue: CGFloat(rgb & 0xFF) / 255,
                alpha: 1
            )
        }
    }
#endif

extension View {
    /// Ekran içeriğini tam alana yayar ve palet zemin rengini uygular.
    func screenBackground() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.background)
    }
}
