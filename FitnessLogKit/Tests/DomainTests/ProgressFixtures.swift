import Foundation

@testable import Domain

let bench = Exercise(
    id: 1, name: "Bench Press", muscleGroup: .chest, equipment: .barbell, type: .weightReps, isCustom: false
)
let squat = Exercise(
    id: 2, name: "Squat", muscleGroup: .quads, equipment: .barbell, type: .weightReps, isCustom: false
)
let pullUp = Exercise(
    id: 3, name: "Pull Up", muscleGroup: .back, equipment: .bodyweight, type: .bodyweightReps, isCustom: false
)

/// UTC takvimi (testler saat diliminden bağımsız olsun); `firstWeekday` 2 = Pazartesi.
func utcCalendar(firstWeekday: Int = 2) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    calendar.firstWeekday = firstWeekday
    return calendar
}

/// "2026-11-02" gibi bir günün `calendar`'daki `hour`:00'ı.
func at(_ day: String, hour: Int = 18, calendar: Calendar = utcCalendar()) -> Date {
    let parts = day.split(separator: "-").compactMap { Int($0) }
    let components = DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: hour)
    guard let date = calendar.date(from: components) else { preconditionFailure("Geçersiz gün: \(day)") }
    return date
}

/// Tamamlanmış set.
func lift(_ weightKg: Double, _ reps: Int, completed: Bool = true) -> WorkoutSet {
    WorkoutSet(position: 0, weightKg: weightKg, reps: reps, completed: completed)
}

/// `startedAt`'te başlayıp bir saat sonra bitmiş antrenman; egzersizler verilen sırayla.
func finishedWorkout(_ id: Int64, _ startedAt: Date, _ exercises: (Exercise, [WorkoutSet])...) -> Workout {
    Workout(
        id: id,
        startedAt: startedAt,
        finishedAt: startedAt.addingTimeInterval(3_600),
        exercises: exercises.enumerated().map { index, pair in
            WorkoutExercise(id: Int64(index + 1), exercise: pair.0, position: index, sets: pair.1)
        }
    )
}
