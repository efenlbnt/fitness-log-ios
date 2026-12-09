import Foundation

/// Set alanlarına yazılan metni ayrıştırır ve değerleri alanlarda gösterilecek metne çevirir. Ayrıştırma
/// cihaz dilinden bağımsızdır (iki ondalık ayırıcı da kabul edilir). Ağırlık her zaman kg'dır.
public enum SetInputFormat {
    /// `,` veya `.` ayırıcılı, en fazla 2 ondalıklı ağırlığı ("82", "82,5", "82.25", yazarken "82,") kg olarak
    /// ayrıştırır; baştaki/sondaki boşluk yok sayılır. Geçersizse (fazla ondalık dahil) `nil`: alan bu girdiyi
    /// kabul etmemelidir.
    public static func parseWeightKg(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.wholeMatch(of: /[0-9]+([.,][0-9]{0,2})?/) != nil else { return nil }
        return Double(trimmed.replacingOccurrences(of: ",", with: "."))
    }

    /// Pozitif tam sayı tekrarı ayrıştırır; aksi halde `nil`.
    public static func parseReps(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.wholeMatch(of: /[0-9]+/) != nil, let reps = Int(trimmed), reps > 0 else { return nil }
        return reps
    }

    /// Saniye ("90") veya dakika:saniye ("1:30"; saniye iki hane, 00–59) olarak verilen pozitif süreyi saniye
    /// olarak ayrıştırır; aksi halde `nil`.
    public static func parseDurationSec(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let seconds: Int?
        if trimmed.wholeMatch(of: /[0-9]+/) != nil {
            seconds = Int(trimmed)
        } else if let match = trimmed.wholeMatch(of: /([0-9]+):([0-5][0-9])/), let minutes = Int(match.1),
            let secs = Int(match.2)
        {
            seconds = minutes * secondsPerMinute + secs
        } else {
            seconds = nil
        }
        guard let seconds, seconds > 0 else { return nil }
        return seconds
    }

    /// En fazla 2 ondalıklı, gereksiz ondalıksız ağırlık; ondalık ayırıcı `locale`'inki: "80", "82,5" (tr),
    /// "82.5" (en).
    public static func formatWeight(_ weightKg: Double, locale: Locale) -> String {
        let hundredths = Int64((weightKg * 100).rounded(.toNearestOrEven))
        let whole = hundredths / 100
        let fraction = abs(hundredths % 100)
        guard fraction != 0 else { return "\(whole)" }
        let separator = locale.decimalSeparator ?? "."
        let decimals = fraction % 10 == 0 ? "\(fraction / 10)" : (fraction < 10 ? "0\(fraction)" : "\(fraction)")
        return "\(whole)\(separator)\(decimals)"
    }

    /// Süre dakika:saniye olarak, ör. "1:30", "0:45".
    public static func formatDuration(_ seconds: Int) -> String {
        let secs = seconds % secondsPerMinute
        return "\(seconds / secondsPerMinute):\(secs < 10 ? "0" : "")\(secs)"
    }

    private static let secondsPerMinute = 60
}
