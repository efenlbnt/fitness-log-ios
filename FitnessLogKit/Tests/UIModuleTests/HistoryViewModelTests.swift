import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Geçmiş: ay aralığı ve değiştirme, takvim işaretleri, gün süzgeci, liste satırları.
@MainActor
struct HistoryViewModelTests {
    private let store = InMemoryStore()
    private let exercises: FakeExerciseRepository
    private let workouts: FakeWorkoutRepository

    init() {
        exercises = FakeExerciseRepository(store: store)
        workouts = FakeWorkoutRepository(store: store)
    }

    @Test func showsTheCurrentMonthAndDoesNotGoPastIt() {
        let viewModel = makeHistoryViewModel(repository: workouts)

        let december = DateInterval(start: istanbulDate(2026, 12, 1), end: istanbulDate(2027, 1, 1))
        #expect(viewModel.uiState.month == december)
        #expect(!viewModel.uiState.canGoToNextMonth)
        viewModel.onEvent(.nextMonthTapped)
        #expect(viewModel.uiState.month.start == istanbulDate(2026, 12, 1))
    }

    @Test func changingMonthShowsOnlyThatMonthsWorkouts() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let set = completedSet(weightKg: 100, reps: 5)
        let november = try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 11, 30, hour: 23), exerciseId: benchId, sets: [set], to: workouts)
        let december = try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 12, 1), exerciseId: benchId, sets: [set], to: workouts)
        let viewModel = makeHistoryViewModel(repository: workouts)
        var observation = Task { await viewModel.observeWorkouts() }
        defer { observation.cancel() }
        try await eventually { viewModel.uiState.workouts?.map(\.id) == [december] }

        viewModel.onEvent(.previousMonthTapped)

        let novemberMonth = DateInterval(start: istanbulDate(2026, 11, 1), end: istanbulDate(2026, 12, 1))
        #expect(viewModel.uiState.month == novemberMonth)
        #expect(viewModel.uiState.canGoToNextMonth)
        // Yeni ayın listesi yüklenene kadar önceki ayınki gösterilmez.
        #expect(viewModel.uiState.workouts == nil)
        observation.cancel()
        observation = Task { await viewModel.observeWorkouts() }
        try await eventually { viewModel.uiState.workouts?.map(\.id) == [november] }

        viewModel.onEvent(.nextMonthTapped)
        #expect(viewModel.uiState.month.start == istanbulDate(2026, 12, 1))
    }

    @Test func calendarStartsOnTheLocalesFirstWeekdayAndMarksDays() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 12, 3, hour: 7), exerciseId: benchId,
            sets: [completedSet(weightKg: 60, reps: 5)],
            to: workouts)
        let turkish = makeHistoryViewModel(repository: workouts, locale: "tr_TR")
        let english = makeHistoryViewModel(repository: workouts, locale: "en_US")
        let observation = Task { await turkish.observeWorkouts() }
        defer { observation.cancel() }
        try await eventually { turkish.uiState.workouts?.count == 1 }

        // 1 Aralık 2026 salı: Pazartesi başlangıçta 1, pazar başlangıçta 2 boş hücre.
        let turkishWeeks = turkish.uiState.weeks
        #expect(turkish.uiState.weekdaySymbols.first == "Pzt")
        #expect(turkishWeeks.first?.prefix(2).map { $0?.day } == [nil, 1])
        #expect(turkishWeeks.allSatisfy { $0.count == 7 })
        #expect(turkishWeeks.flatMap { $0 }.compactMap { $0 }.count == 31)
        #expect(english.uiState.weekdaySymbols.first == "Sun")
        #expect(english.uiState.weeks.first?.prefix(3).map { $0?.day } == [nil, nil, 1])

        let days = turkishWeeks.flatMap { $0 }.compactMap { $0 }
        #expect(days.filter(\.hasWorkout).map(\.day) == [3])
        #expect(days.filter(\.isToday).map(\.day) == [15])
    }

    @Test func tappingADayFiltersTheListUntilTappedAgainOrTheMonthChanges() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let set = completedSet(weightKg: 60, reps: 5)
        let third = try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 12, 3, hour: 7), exerciseId: benchId, sets: [set], to: workouts)
        let tenth = try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 12, 10, hour: 7), exerciseId: benchId, sets: [set], to: workouts)
        let viewModel = makeHistoryViewModel(repository: workouts)
        let observation = Task { await viewModel.observeWorkouts() }
        defer { observation.cancel() }
        try await eventually { viewModel.uiState.workouts?.map(\.id) == [tenth, third] }

        viewModel.onEvent(.dayTapped(istanbulDate(2026, 12, 3, hour: 15)))
        #expect(viewModel.uiState.selectedDay == istanbulDate(2026, 12, 3))
        #expect(viewModel.uiState.workouts?.map(\.id) == [third])
        #expect(viewModel.uiState.weeks.flatMap { $0 }.compactMap { $0 }.filter(\.isSelected).map(\.day) == [3])

        viewModel.onEvent(.dayTapped(istanbulDate(2026, 12, 3)))
        #expect(viewModel.uiState.selectedDay == nil)

        viewModel.onEvent(.dayTapped(istanbulDate(2026, 12, 15)))
        #expect(viewModel.uiState.workouts?.isEmpty == true)
        viewModel.onEvent(.dayFilterCleared)
        #expect(viewModel.uiState.workouts?.count == 2)

        viewModel.onEvent(.dayTapped(istanbulDate(2026, 12, 3)))
        viewModel.onEvent(.previousMonthTapped)
        #expect(viewModel.uiState.selectedDay == nil)
    }

    @Test func aReadFailureShowsAnErrorInsteadOfAnEmptyMonth() async throws {
        let failing = StubWorkoutRepository(
            base: workouts,
            finishedInInterval: AsyncThrowingStream { $0.finish(throwing: StubWorkoutRepository.ReadError()) })
        let viewModel = makeHistoryViewModel(repository: failing)

        await viewModel.observeWorkouts()

        #expect(viewModel.uiState.loadFailed)
        #expect(viewModel.uiState.workouts == nil)
    }

    @Test func rowsShowNameDurationExerciseCountAndVolume() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let plankId = try await addLibraryExercise("Plank", type: .duration, to: exercises)
        try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 12, 2), exerciseId: benchId,
            sets: [completedSet(weightKg: 100, reps: 5), completedSet(weightKg: 80, reps: 10)], to: workouts)
        try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 12, 4), exerciseId: plankId, sets: [completedSet(durationSec: 60)],
            to: workouts)
        let viewModel = makeHistoryViewModel(repository: workouts)
        let observation = Task { await viewModel.observeWorkouts() }
        defer { observation.cancel() }
        try await eventually { viewModel.uiState.workouts?.count == 2 }

        let rows = try #require(viewModel.uiState.workouts)
        #expect(rows.map(\.name) == [nil, nil])
        #expect(rows.map(\.volumeKg) == [0, 1_300])
        #expect(rows.map(\.duration) == [3_600, 3_600])
        #expect(rows.map(\.exerciseCount) == [1, 1])
    }
}

/// Europe/Istanbul (DST yok) takvimli, saati 15 Aralık 2026 12:00 olan Geçmiş ViewModel'i.
@MainActor
func makeHistoryViewModel(repository: any WorkoutRepository, locale: String = "tr_TR") -> HistoryViewModel {
    HistoryViewModel(
        repository: repository, clock: .fixed(istanbulDate(2026, 12, 15, hour: 12)), calendar: historyCalendar(locale))
}

func historyCalendar(_ locale: String = "tr_TR") -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: locale)  // Haftanın ilk günü ve gün adları buradan.
    calendar.timeZone = TimeZone(identifier: "Europe/Istanbul") ?? .gmt
    return calendar
}

/// `historyCalendar()` saat diliminde verilen an.
func istanbulDate(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) -> Date {
    historyCalendar().date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
}
