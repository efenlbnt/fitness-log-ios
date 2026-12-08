import Foundation

/// Şu anki zamanın tek kaynağı; `Date()` doğrudan çağrılmaz, bu değer enjekte edilir.
/// Adı `AppClock`: Swift standart kütüphanesindeki `Clock` protokolüyle çakışmasın diye.
public struct AppClock: Sendable {
    private let nowProvider: @Sendable () -> Date

    public init(now: @escaping @Sendable () -> Date) {
        self.nowProvider = now
    }

    public func now() -> Date {
        nowProvider()
    }

    public static let system = AppClock { Date() }

    /// Testler ve preview'lar için sabit zaman.
    public static func fixed(_ date: Date) -> AppClock {
        AppClock { date }
    }
}
