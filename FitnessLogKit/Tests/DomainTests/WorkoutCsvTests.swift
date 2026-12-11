import Domain
import Foundation
import Testing

/// `WorkoutCsv` biçimi (spec §10); beklenen çıktılar Android `WorkoutCsvTest` ile aynıdır. Saat dilimi İstanbul
/// (UTC+3, DST yok).
struct WorkoutCsvTests {
    private let istanbul = TimeZone(identifier: "Europe/Istanbul") ?? .gmt
    private let english = Locale(identifier: "en_US")
    private let turkish = Locale(identifier: "tr_TR")
    private let header = WorkoutCsv.header.joined(separator: ",")
    /// 2026-12-01 18:00 İstanbul.
    private let start = Date(timeIntervalSince1970: 1_796_137_200)

    private static let bench = Exercise(
        id: 1, name: "Bench Press", muscleGroup: .chest, equipment: .barbell, type: .weightReps, isCustom: false
    )
    private static let benchWithTr = Exercise(
        id: 1, name: "Bench Press", nameTr: "Göğüs Presi", muscleGroup: .chest, equipment: .barbell,
        type: .weightReps, isCustom: false
    )
    private static let plank = Exercise(
        id: 2, name: "Plank", nameTr: "Plank TR", muscleGroup: .core, equipment: .bodyweight, type: .duration,
        isCustom: false
    )
    private static let pullUp = Exercise(
        id: 3, name: "Pull-up", muscleGroup: .back, equipment: .bodyweight, type: .bodyweightReps, isCustom: false
    )

    private func csv(_ workouts: [Workout], locale: Locale? = nil) -> WorkoutCsvExport {
        WorkoutCsv.make(workouts, timeZone: istanbul, locale: locale ?? english)
    }

    /// Başlıktan sonraki satırlar (hücre içinde CRLF olmayan çıktılar için).
    private func rows(_ workouts: Workout..., locale: Locale? = nil) -> [String] {
        // Son CRLF'ten sonra boş parça kalır; Swift'te `"\r\n"` tek `Character` olduğu için `dropLast(2)` kullanılmaz.
        Array(csv(workouts, locale: locale).text.components(separatedBy: "\r\n").dropFirst().dropLast())
    }

    private func finished(
        id: Int64 = 1,
        name: String? = nil,
        note: String? = nil,
        startedAt: Date? = nil,
        duration: TimeInterval = 3_600,
        exercises: [WorkoutExercise]? = nil
    ) -> Workout {
        let startedAt = startedAt ?? start
        return Workout(
            id: id,
            startedAt: startedAt,
            finishedAt: startedAt.addingTimeInterval(duration),
            name: name,
            note: note,
            exercises: exercises ?? [performed(set(weightKg: 50, reps: 5))]
        )
    }

    private func performed(_ sets: WorkoutSet..., exercise: Exercise = bench, position: Int = 0) -> WorkoutExercise {
        WorkoutExercise(exercise: exercise, position: position, sets: sets)
    }

    private func set(
        weightKg: Double? = nil, reps: Int? = nil, durationSec: Int? = nil, rpe: Double? = nil, completed: Bool = true
    ) -> WorkoutSet {
        WorkoutSet(
            position: 0, weightKg: weightKg, reps: reps, durationSec: durationSec, rpe: rpe, completed: completed
        )
    }

    /// Tek veri satırının `set_number`'dan sonraki hücreleri (weight_kg … rpe).
    private func setCells(weightKg: Double? = nil, rpe: Double? = nil) throws -> String {
        let row = try #require(rows(finished(exercises: [performed(set(weightKg: weightKg, reps: 1, rpe: rpe))])).first)
        let prefix = ",Bench Press,WEIGHT_REPS,1,"
        let range = try #require(row.range(of: prefix))
        return String(row[range.upperBound...])
    }

    private func cell(_ index: Int, of row: String?) -> String? {
        row?.components(separatedBy: ",")[index]
    }

    // MARK: - Dosya yapısı

    @Test func writesBomHeaderAndOneCrlfRowPerCompletedSetOldestWorkoutFirst() {
        let older = Workout(
            id: 7,
            startedAt: start,
            finishedAt: start.addingTimeInterval(65 * 60 + 30),
            name: "Push, heavy",
            note: "=1+1 \"fast\"",
            exercises: [
                performed(
                    WorkoutSet(position: 0, weightKg: 82.5, reps: 5, rpe: 8, completed: true),
                    WorkoutSet(position: 1, weightKg: 85, reps: 3, completed: false),
                    WorkoutSet(position: 2, weightKg: 1.23456, reps: 1, completed: true),
                    exercise: Self.benchWithTr
                ),
                performed(WorkoutSet(position: 0, durationSec: 60, completed: true), exercise: Self.plank, position: 1),
            ]
        )
        // 2026-12-03 08:00 İstanbul.
        let newer = finished(
            id: 9,
            startedAt: Date(timeIntervalSince1970: 1_796_274_000),
            duration: 30 * 60,
            exercises: [performed(set(weightKg: 100, reps: 1))]
        )
        var inProgress = newer
        inProgress.id = 10
        inProgress.finishedAt = nil

        let export = csv([newer, inProgress, older], locale: turkish)

        let olderCells = "7,2026-12-01,18:00,19:05,65,\"Push, heavy\",\"'=1+1 \"\"fast\"\"\""
        #expect(
            export.text == "\u{FEFF}\(header)\r\n"
                + "\(olderCells),Göğüs Presi,WEIGHT_REPS,1,82.5,5,,8\r\n"
                + "\(olderCells),Göğüs Presi,WEIGHT_REPS,2,1.235,1,,\r\n"
                + "\(olderCells),Plank TR,DURATION,1,,,60,\r\n"
                + "9,2026-12-03,08:00,08:30,30,,,Bench Press,WEIGHT_REPS,1,100,1,,\r\n"
        )
        #expect(export.workoutCount == 2)
    }

    @Test func headerIsExactlyTheDocumentedColumns() {
        #expect(
            csv([]).text
                == "\u{FEFF}workout_id,date,start_time,end_time,duration_min,workout_name,workout_note,exercise,"
                + "exercise_type,set_number,weight_kg,reps,duration_sec,rpe\r\n"
        )
    }

    @Test func withoutWorkoutsWritesOnlyTheHeader() {
        #expect(csv([]) == WorkoutCsvExport(text: "\u{FEFF}\(header)\r\n", workoutCount: 0))
    }

    @Test func dataStartsWithTheUtf8Bom() {
        #expect(Array(csv([]).data.prefix(3)) == [0xEF, 0xBB, 0xBF])
    }

    @Test func everyLineEndsWithCrlfAndThereIsNoBareLineBreak() {
        let text = csv([finished(id: 1), finished(id: 2, startedAt: start.addingTimeInterval(86_400))]).text

        #expect(text.hasSuffix("\r\n"))
        #expect(text.components(separatedBy: "\r\n").count - 1 == 3)
        let withoutCrlf = text.replacingOccurrences(of: "\r\n", with: "")
        #expect(!withoutCrlf.unicodeScalars.contains("\n"))
        #expect(!withoutCrlf.unicodeScalars.contains("\r"))
    }

    // MARK: - Metin hücreleri

    @Test(arguments: [
        ("=SUM(A1)", "'=SUM(A1)"), ("+1", "'+1"), ("-1", "'-1"), ("@x", "'@x"), ("\tx", "'\tx"),
    ])
    func textStartingWithFormulaCharactersIsGuarded(name: String, expected: String) {
        #expect(cell(5, of: rows(finished(name: name)).first) == expected)
    }

    @Test func carriageReturnIsGuardedAndQuoted() {
        #expect(cell(5, of: rows(finished(name: "\rx")).first) == "\"'\rx\"")
        // `"\r\n"` Swift'te tek `Character`; koruma yine de uygulanır.
        #expect(csv([finished(name: "\r\nx")]).text.contains(",60,\"'\r\nx\",,Bench Press,"))
    }

    @Test func formulaCharactersInsideTextAndEmptyTextAreNotGuarded() {
        #expect(cell(5, of: rows(finished(name: "a=b-c+d@e")).first) == "a=b-c+d@e")
        #expect(cell(5, of: rows(finished(name: " =1")).first) == " =1")
        #expect(cell(5, of: rows(finished(name: "")).first)?.isEmpty == true)
    }

    @Test func exerciseNameIsGuardedAndQuotedLikeOtherText() {
        let custom = Exercise(
            id: 50, name: "-Curl, \"EZ\" bar", muscleGroup: .biceps, equipment: .barbell, type: .weightReps,
            isCustom: true
        )

        let row = rows(finished(exercises: [performed(set(weightKg: 20, reps: 10), exercise: custom)]))

        #expect(row == ["1,2026-12-01,18:00,19:00,60,,,\"'-Curl, \"\"EZ\"\" bar\",WEIGHT_REPS,1,20,10,,"])
    }

    @Test(arguments: [
        ("say \"hi\"", "\"say \"\"hi\"\"\""),
        ("a,b", "\"a,b\""),
        ("line1\nline2", "\"line1\nline2\""),
        ("line1\r\nline2", "\"line1\r\nline2\""),
        ("plain text", "plain text"),
    ])
    func quotesAreDoubledAndCommaOrLineBreaksAreQuoted(note: String, expected: String) {
        #expect(csv([finished(note: note)]).text.contains(",,\(expected),Bench Press,"))
    }

    // MARK: - Sayılar

    @Test func numberCellsAreNeverGuarded() throws {
        #expect(try setCells(weightKg: -2.5, rpe: -1) == "-2.5,1,,-1")
    }

    @Test func decimalsRoundHalfUpToThreePlacesWithoutTrailingZeros() throws {
        #expect(try setCells(weightKg: 2.0005) == "2.001,1,,")
        #expect(try setCells(weightKg: 2.0004) == "2,1,,")
        #expect(try setCells(weightKg: 0.0005) == "0.001,1,,")
        #expect(try setCells(weightKg: 0.0004) == "0,1,,")
        #expect(try setCells(weightKg: 82.50, rpe: 7.5) == "82.5,1,,7.5")
        #expect(try setCells(weightKg: 20, rpe: 10) == "20,1,,10")
        // 135 lb olarak girilen ağırlık kg'da yazılır.
        #expect(try setCells(weightKg: WeightUnit.lb.toKg(135)) == "61.235,1,,")
    }

    @Test func largeAndTinyNumbersHaveNoGroupingAndNoExponent() throws {
        #expect(try setCells(weightKg: 1_234.5) == "1234.5,1,,")
        #expect(try setCells(weightKg: 1_000) == "1000,1,,")
        #expect(try setCells(weightKg: 1e7) == "10000000,1,,")
        #expect(try setCells(weightKg: 0.0001) == "0,1,,")
    }

    @Test func numbersDoNotDependOnTheLocale() {
        let workout = finished(exercises: [performed(set(weightKg: 1_234.5, reps: 1_000, rpe: 7.5))])

        #expect(csv([workout], locale: turkish).text == csv([workout], locale: Locale(identifier: "de_DE")).text)
        #expect(rows(workout, locale: turkish).first?.hasSuffix(",1234.5,1000,,7.5") == true)
    }

    // MARK: - Tarih ve süre

    @Test func workoutOverMidnightKeepsItsStartDateWithCorrectEndTimeAndDuration() {
        // 23:30 İstanbul.
        let startedAt = start.addingTimeInterval(5.5 * 3_600)

        let row = rows(finished(startedAt: startedAt, duration: 75 * 60)).first

        #expect(row?.hasPrefix("1,2026-12-01,23:30,00:45,75,") == true)
    }

    @Test func durationIsWholeMinutesRoundedDown() {
        #expect(rows(finished(duration: 59 * 60 + 59)).first?.hasPrefix("1,2026-12-01,18:00,18:59,59,") == true)
    }

    @Test func datesAndTimesAreInTheGivenTimeZone() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))

        let text = WorkoutCsv.make([finished()], timeZone: utc, locale: english).text

        #expect(text.contains("\r\n1,2026-12-01,15:00,16:00,60,"))
    }

    @Test func fileNameContainsTheLocalDate() throws {
        // 2026-12-05 23:30 UTC = 2026-12-06 02:30 İstanbul.
        let date = Date(timeIntervalSince1970: 1_796_513_400)

        #expect(WorkoutCsv.fileName(for: date, timeZone: istanbul) == "fitness-log-2026-12-06.csv")
        let utc = try #require(TimeZone(identifier: "UTC"))
        #expect(WorkoutCsv.fileName(for: date, timeZone: utc) == "fitness-log-2026-12-05.csv")
    }

    // MARK: - Seçim ve sıra

    @Test func workoutsWithTheSameStartAreOrderedByIdWhateverTheInputOrder() {
        let first = finished(id: 3, name: "A")
        let second = finished(id: 5, name: "B")

        let expected = rows(first, second)

        #expect(expected.map { $0.prefix(1) } == ["3", "5"])
        #expect(rows(second, first) == expected)
    }

    @Test func finishedWorkoutWithoutCompletedSetsIsNotCountedAndWritesNoRow() {
        let onlyIncomplete = finished(id: 1, exercises: [performed(set(weightKg: 50, reps: 5, completed: false))])
        let noExercises = finished(id: 2, exercises: [])
        let counted = finished(id: 3)

        let export = csv([onlyIncomplete, noExercises, counted])

        #expect(export.workoutCount == 1)
        #expect(rows(onlyIncomplete, noExercises, counted).map { $0.prefix(2) } == ["3,"])
    }

    @Test func setNumberCountsOnlyCompletedSets() {
        let workout = finished(exercises: [
            performed(
                set(weightKg: 40, reps: 5, completed: false),
                set(weightKg: 50, reps: 5),
                set(weightKg: 55, reps: 5, completed: false),
                set(weightKg: 60, reps: 5)
            )
        ])

        let setNumbersAndWeights = rows(workout).map { $0.components(separatedBy: ",")[9...10].joined(separator: ",") }

        #expect(setNumbersAndWeights == ["1,50", "2,60"])
    }

    // MARK: - Egzersiz adı

    @Test func exerciseNameTurkishUsesNameTrOrFallsBackToNameOtherLanguagesUseName() {
        let customWithoutTr = Exercise(
            id: 60, name: "My Press", muscleGroup: .chest, equipment: .barbell, type: .weightReps, isCustom: true
        )
        let workout = finished(exercises: [
            performed(set(weightKg: 50, reps: 5), exercise: Self.benchWithTr),
            performed(set(weightKg: 50, reps: 5), exercise: customWithoutTr, position: 1),
        ])
        func names(_ identifier: String) -> [String?] {
            rows(workout, locale: Locale(identifier: identifier)).map { cell(7, of: $0) }
        }

        #expect(names("tr_TR") == ["Göğüs Presi", "My Press"])
        #expect(names("tr") == ["Göğüs Presi", "My Press"])
        #expect(names("en_US") == ["Bench Press", "My Press"])
        #expect(names("de_DE") == ["Bench Press", "My Press"])
    }

    @Test func missingValuesAreEmptyCells() {
        let row = rows(finished(exercises: [performed(set(reps: 8), exercise: Self.pullUp)])).first

        #expect(row == "1,2026-12-01,18:00,19:00,60,,,Pull-up,BODYWEIGHT_REPS,1,,8,,")
        #expect(row?.components(separatedBy: ",").count == WorkoutCsv.header.count)
    }
}
