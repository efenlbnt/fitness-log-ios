import Foundation

/// Ekranlarda gösterilen sayıların tek biçim kaynağı (spec §8): yuvarlama yarım yukarı (HALF_UP,
/// `.toNearestOrAwayFromZero`), ayırıcılar ve basamak gruplaması `locale`'inki ("1,101.25" en, "1.101,25" tr).
///
/// Değer gösterilecek birimde verilir (kg/lb dönüşümü UI'ın işidir). Düzenlenebilir alanların metni bunu değil,
/// gruplamasız `SetInputFormat`'ı kullanır.
public enum DisplayNumberFormat {
    /// Kaldırılan ağırlık: en fazla 2 ondalık, gereksiz ondalıksız ("80", "82.5", "101.25").
    public static func weight(_ value: Double, locale: Locale) -> String {
        format(value, maxFractionDigits: 2, locale: locale)
    }

    /// Tahmini 1RM gibi tahmini değer: en fazla 1 ondalık ("107.7", "100").
    public static func estimate(_ value: Double, locale: Locale) -> String {
        format(value, maxFractionDigits: 1, locale: locale)
    }

    /// Hacim: tam sayı ("4,250").
    public static func volume(_ value: Double, locale: Locale) -> String {
        format(value, maxFractionDigits: 0, locale: locale)
    }

    /// Rekor değeri, türünün biçimiyle: ağırlık, tahmin veya hacim.
    public static func recordValue(_ value: Double, type: RecordType, locale: Locale) -> String {
        switch type {
        case .heaviestWeight: weight(value, locale: locale)
        case .estimatedOneRepMax: estimate(value, locale: locale)
        case .workoutVolume: volume(value, locale: locale)
        }
    }

    private static func format(_ value: Double, maxFractionDigits: Int, locale: Locale) -> String {
        value.formatted(
            .number
                .precision(.fractionLength(0...maxFractionDigits))
                .rounded(rule: .toNearestOrAwayFromZero)
                .locale(locale)
        )
    }
}
