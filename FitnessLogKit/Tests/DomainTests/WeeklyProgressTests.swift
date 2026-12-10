import Foundation
import Testing

@testable import Domain

struct WeeklyProgressTests {
    /// Çarşamba; haftası (Pazartesi başlangıçlı) 2026-11-30'da başlar.
    private let now = at("2026-12-02", hour: 12)
    private let calendar = utcCalendar()

    private func workoutsOn(_ days: String..., hour: Int = 18) -> [Workout] {
        days.map { finishedWorkout(0, at($0, hour: hour)) }
    }

    private func workoutWithVolume(_ day: String, _ volumeKg: Double) -> Workout {
        finishedWorkout(0, at(day), (bench, [lift(volumeKg, 1)]))
    }

    private func streak(_ workouts: [Workout], now: Date? = nil, calendar: Calendar? = nil) -> WeeklyStreak {
        WeeklyProgress.streak(of: workouts, now: now ?? self.now, calendar: calendar ?? self.calendar)
    }

    @Test func streakOfNoWorkoutsIsZero() {
        #expect(streak([]) == WeeklyStreak(weeks: 0, daysThisWeek: 0, targetDays: 4))
    }

    @Test func streakCountsConsecutiveWeeksAndSkipsUnfinishedCurrentWeek() {
        let workouts =
            // Bu hafta 2 gün: hedefin altında, sayılmaz ama seriyi de bozmaz.
            workoutsOn("2026-11-30", "2026-12-02")
            // Geçen hafta 5 antrenman, 4 farklı gün (Salı iki kez).
            + workoutsOn("2026-11-23", "2026-11-24", "2026-11-26", "2026-11-28") + workoutsOn("2026-11-24", hour: 7)
            // İki hafta önce 4 gün.
            + workoutsOn("2026-11-16", "2026-11-17", "2026-11-19", "2026-11-21")
            // Üç hafta önce yalnızca 3 gün: seri biter.
            + workoutsOn("2026-11-09", "2026-11-11", "2026-11-13")
            // Dört hafta önce 4 gün, ama boşluğun arkasında.
            + workoutsOn("2026-11-02", "2026-11-03", "2026-11-05", "2026-11-07")

        #expect(streak(workouts) == WeeklyStreak(weeks: 2, daysThisWeek: 2, targetDays: 4))
    }

    @Test func twoWorkoutsOnTheSameDayCountAsOneDay() {
        // Geçen hafta 4 antrenman ama 3 farklı gün.
        let workouts = workoutsOn("2026-11-23", "2026-11-24", "2026-11-25") + workoutsOn("2026-11-25", hour: 7)

        #expect(streak(workouts).weeks == 0)
    }

    @Test func currentWeekCountsOnceItReachesTheTarget() {
        let sunday = at("2026-12-06", hour: 20)
        let workouts =
            workoutsOn("2026-11-30", "2026-12-01", "2026-12-03", "2026-12-06")
            + workoutsOn("2026-11-23", "2026-11-24", "2026-11-25", "2026-11-26")

        #expect(streak(workouts, now: sunday) == WeeklyStreak(weeks: 2, daysThisWeek: 4, targetDays: 4))
    }

    @Test func weekWithoutWorkoutsBreaksTheStreak() {
        let workouts =
            workoutsOn("2026-11-23", "2026-11-24", "2026-11-25", "2026-11-26")
            // İki hafta önce hiç yok; üç hafta önce 4 gün ama boşluğun arkasında.
            + workoutsOn("2026-11-09", "2026-11-10", "2026-11-11", "2026-11-12")

        #expect(streak(workouts) == WeeklyStreak(weeks: 1, daysThisWeek: 0, targetDays: 4))
    }

    @Test func streakUsesTheGivenTargetDays() {
        // Geçen hafta 2 gün, iki hafta önce 1 gün.
        let workouts = workoutsOn("2026-11-23", "2026-11-25", "2026-11-18")

        let result = WeeklyProgress.streak(of: workouts, now: now, calendar: calendar, targetDays: 2)
        #expect(result == WeeklyStreak(weeks: 1, daysThisWeek: 0, targetDays: 2))
        #expect(WeeklyProgress.streak(of: workouts, now: now, calendar: calendar, targetDays: 1).weeks == 2)
    }

    @Test func streakDependsOnTheFirstDayOfWeek() {
        // Pazar–Çarşamba: Pazar başlangıçlı tek hafta, Pazartesi başlangıçlıda iki haftaya bölünür.
        let workouts = workoutsOn("2026-11-22", "2026-11-23", "2026-11-24", "2026-11-25")
        let sundayFirst = utcCalendar(firstWeekday: 1)

        #expect(WeeklyProgress.weekStart(of: at("2026-11-22"), calendar: sundayFirst) == at("2026-11-22", hour: 0))
        #expect(WeeklyProgress.weekStart(of: at("2026-11-22"), calendar: calendar) == at("2026-11-16", hour: 0))
        #expect(streak(workouts, calendar: sundayFirst).weeks == 1)
        #expect(streak(workouts).weeks == 0)
    }

    @Test func streakUsesTheLocalDayOfTheCalendarsTimeZone() throws {
        var istanbul = utcCalendar()
        istanbul.timeZone = try #require(TimeZone(identifier: "Europe/Istanbul"))
        // Pazar 22:30 UTC, İstanbul'da (UTC+3) Pazartesi 01:30: bu haftanın ilk günü.
        let workouts = workoutsOn("2026-11-24", "2026-11-25", "2026-11-26") + workoutsOn("2026-11-29", hour: 22)

        #expect(streak(workouts) == WeeklyStreak(weeks: 1, daysThisWeek: 0, targetDays: 4))
        #expect(streak(workouts, calendar: istanbul) == WeeklyStreak(weeks: 0, daysThisWeek: 1, targetDays: 4))
    }

    @Test func weekBoundaryIsMidnightOfTheFirstWeekday() {
        // Şimdi tam Pazartesi 00:00: Pazar 23:59:59 geçen haftaya, Pazartesi 00:00 bu haftaya ait.
        let mondayMidnight = at("2026-11-30", hour: 0)
        let workouts =
            workoutsOn("2026-11-24", "2026-11-25", "2026-11-26")
            + [finishedWorkout(0, mondayMidnight.addingTimeInterval(-1)), finishedWorkout(0, mondayMidnight)]

        #expect(streak(workouts, now: mondayMidnight) == WeeklyStreak(weeks: 1, daysThisWeek: 1, targetDays: 4))
        let lastSecondOfSunday = mondayMidnight.addingTimeInterval(-1)
        #expect(WeeklyProgress.weekStart(of: lastSecondOfSunday, calendar: calendar) == at("2026-11-23", hour: 0))
        #expect(WeeklyProgress.weekStart(of: mondayMidnight, calendar: calendar) == mondayMidnight)
    }

    @Test func volumesCoverTwelveWeeksOldestFirstWithEmptyWeeksAsZero() {
        let workouts = [
            // On iki hafta önce: pencerenin dışında.
            workoutWithVolume("2026-09-07", 999),
            // On bir hafta önce: gösterilen en eski hafta.
            workoutWithVolume("2026-09-14", 100),
            // Bu hafta: iki antrenman toplanır.
            workoutWithVolume("2026-11-30", 200),
            workoutWithVolume("2026-12-02", 50),
        ]

        let volumes = WeeklyProgress.volumes(of: workouts, now: now, calendar: calendar)

        #expect(volumes.count == 12)
        #expect(volumes.first == WeekVolume(weekStart: at("2026-09-14", hour: 0), volumeKg: 100))
        #expect(volumes.last == WeekVolume(weekStart: at("2026-11-30", hour: 0), volumeKg: 250))
        #expect(volumes.dropFirst().dropLast().allSatisfy { $0.volumeKg == 0 })
    }

    @Test func volumesOfNoWorkoutsAreTwelveZeroWeeks() {
        let volumes = WeeklyProgress.volumes(of: [], now: now, calendar: calendar)

        #expect(volumes.map(\.volumeKg) == Array(repeating: 0, count: 12))
    }

    @Test func volumesPutSundayInTheWeekOfTheFirstWeekday() {
        let sunday = [workoutWithVolume("2026-11-29", 100)]
        let sundayFirst = utcCalendar(firstWeekday: 1)

        // Pazar, ABD haftasında bu haftayı başlatır; Türk haftasında geçen haftayı bitirir.
        #expect(WeeklyProgress.volumes(of: sunday, now: now, calendar: sundayFirst).last?.volumeKg == 100)
        #expect(WeeklyProgress.volumes(of: sunday, now: now, calendar: calendar).suffix(2).map(\.volumeKg) == [100, 0])
    }

    @Test func thisWeekCountsWorkoutsAndVolumeOfTheCurrentWeek() {
        let workouts = [
            workoutWithVolume("2026-11-29", 999),
            workoutWithVolume("2026-11-30", 200),
            workoutWithVolume("2026-12-02", 50),
        ]

        #expect(
            WeeklyProgress.thisWeek(of: workouts, now: now, calendar: calendar)
                == WeekSummary(workoutCount: 2, volumeKg: 250))
        let empty = WeeklyProgress.thisWeek(of: [], now: now, calendar: calendar)
        #expect(empty == WeekSummary(workoutCount: 0, volumeKg: 0))
    }
}
