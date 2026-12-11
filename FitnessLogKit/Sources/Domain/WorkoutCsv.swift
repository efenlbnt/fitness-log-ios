import Foundation

/// Dışa aktarılan CSV metni ve içindeki antrenman sayısı.
public struct WorkoutCsvExport: Sendable, Hashable {
    /// BOM'la başlayan tam dosya metni.
    public var text: String
    /// Yazılan antrenman sayısı (en az bir tamamlanmış seti olan bitmiş antrenmanlar); `0` ise yalnızca başlık
    /// vardır ve kullanıcıya bilgi verilir (spec §10).
    public var workoutCount: Int

    public init(text: String, workoutCount: Int) {
        self.text = text
        self.workoutCount = workoutCount
    }

    /// Dosyaya yazılacak UTF-8 baytları (BOM dahil).
    public var data: Data { Data(text.utf8) }
}

/// Antrenmanların Excel, Numbers ve Google Sheets'te düzgün açılan CSV'si (spec §10; Android `WorkoutCsv.kt` ile
/// aynı sütunlar ve biçim): UTF-8 BOM, `,` ayraç, CRLF satır sonu, RFC 4180 tırnaklama. Bitmiş antrenmanların her
/// tamamlanmış seti bir satırdır. Ağırlık her zaman kg.
public enum WorkoutCsv {
    /// Sabit İngilizce başlık; sütunlar uygulama diline bağlı değildir.
    public static let header = [
        "workout_id",
        "date",
        "start_time",
        "end_time",
        "duration_min",
        "workout_name",
        "workout_note",
        "exercise",
        "exercise_type",
        "set_number",
        "weight_kg",
        "reps",
        "duration_sec",
        "rpe",
    ]

    /// `date` gününde (`timeZone`'da) yapılan dışa aktarma için önerilen dosya adı, ör. `fitness-log-2026-12-05.csv`.
    public static func fileName(for date: Date, timeZone: TimeZone) -> String {
        "fitness-log-\(dateCell(date, calendar: gregorian(timeZone))).csv"
    }

    /// `workouts`'un CSV'si: BOM, başlık, sonra yalnızca bitmiş antrenmanların tamamlanmış setleri; antrenmanlar
    /// `startedAt` artan, eşitlikte `id` artan (girdi sırasından bağımsız), içeride egzersiz ve set sırasıyla.
    ///
    /// - `date`, `start_time`, `end_time` `timeZone`'da yerel (`yyyy-MM-dd`, `HH:mm`); `duration_min` aşağı yuvarlanmış
    ///   tam dakika.
    /// - `exercise` `locale` dilindeki görünen ad (`Exercise.displayName(for:)`); `exercise_type` ham değer.
    /// - `set_number` egzersizin tamamlanmış setlerini 1'den sayar.
    /// - Sayılar locale'siz: `.` ondalık, gruplama ve üs yok; ağırlık ve RPE en çok 3 ondalık (yarım yukarı), sondaki
    ///   sıfırlar olmadan. Eksik değer boş hücre.
    /// - `=`, `+`, `-`, `@`, tab veya CR ile başlayan **metin** hücresine `'` öneki (formül enjeksiyonu); sayılara
    ///   değil.
    public static func make(_ workouts: [Workout], timeZone: TimeZone, locale: Locale) -> WorkoutCsvExport {
        let calendar = gregorian(timeZone)
        var text = "\u{FEFF}"
        appendRow(header, to: &text)
        var workoutCount = 0
        let ordered = workouts.filter { $0.finishedAt != nil }.sorted { ($0.startedAt, $0.id) < ($1.startedAt, $1.id) }
        for workout in ordered {
            let workoutCells = cells(of: workout, calendar: calendar)
            var hasRows = false
            for workoutExercise in workout.exercises {
                let exerciseCells = [
                    textCell(workoutExercise.exercise.displayName(for: locale)),
                    textCell(workoutExercise.exercise.type.rawValue),
                ]
                for (index, set) in workoutExercise.sets.filter(\.completed).enumerated() {
                    let setCells = [
                        String(index + 1),
                        set.weightKg.map(decimalCell) ?? "",
                        set.reps.map(String.init) ?? "",
                        set.durationSec.map(String.init) ?? "",
                        set.rpe.map(decimalCell) ?? "",
                    ]
                    appendRow(workoutCells + exerciseCells + setCells, to: &text)
                    hasRows = true
                }
            }
            if hasRows { workoutCount += 1 }
        }
        return WorkoutCsvExport(text: text, workoutCount: workoutCount)
    }

    private static let maxDecimals = 3
    private static let formulaStarts: Set<Unicode.Scalar> = ["=", "+", "-", "@", "\t", "\r"]
    private static let quoteTriggers: Set<Unicode.Scalar> = [",", "\"", "\r", "\n"]
    private static let posix = Locale(identifier: "en_US_POSIX")

    private static func gregorian(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    private static func appendRow(_ cells: [String], to text: inout String) {
        text += cells.joined(separator: ",")
        text += "\r\n"
    }

    /// Bitmiş bir antrenmanın her satırında tekrarlanan hücreler.
    private static func cells(of workout: Workout, calendar: Calendar) -> [String] {
        [
            String(workout.id),
            dateCell(workout.startedAt, calendar: calendar),
            timeCell(workout.startedAt, calendar: calendar),
            workout.finishedAt.map { timeCell($0, calendar: calendar) } ?? "",
            workout.duration.map { String(max(0, Int(($0 / 60).rounded(.down)))) } ?? "",
            workout.name.map(textCell) ?? "",
            workout.note.map(textCell) ?? "",
        ]
    }

    private static func dateCell(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private static func timeCell(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    /// Metin hücresi: önce formül koruması, sonra RFC 4180 tırnaklama (`,`, `"`, CR veya LF içeriyorsa tırnak içinde,
    /// tırnaklar ikilenmiş). Skaler düzeyinde bakılır: Swift'te `"\r\n"` tek `Character`'dır.
    private static func textCell(_ value: String) -> String {
        let guarded = value.unicodeScalars.first.map(formulaStarts.contains) == true ? "'" + value : value
        guard guarded.unicodeScalars.contains(where: quoteTriggers.contains) else { return guarded }
        return "\"" + guarded.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// En çok `maxDecimals` ondalık (yarım yukarı, sıfırdan uzağa), sondaki sıfırlar ve üs olmadan, `.` ayraçlı.
    /// Android'in `BigDecimal.valueOf(double)`'ı gibi `Double`'ın en kısa ondalık gösteriminden yuvarlar
    /// (`2.0005` → `2.001`).
    private static func decimalCell(_ value: Double) -> String {
        guard value.isFinite, var decimal = Decimal(string: "\(value)", locale: posix) else { return "" }
        var rounded = Decimal()
        NSDecimalRound(&rounded, &decimal, maxDecimals, .plain)
        return NSDecimalNumber(decimal: rounded).stringValue
    }
}
