import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Geçmiş'in ay sınırları yaz saati olan bir saat diliminde (America/New_York; 1 Kasım 2026'da saat geri alınır):
/// ay yerel saatte yarı açık aralıktır, ayın son günü 23:30'daki antrenman o aydadır (spec §7). Saf aralık hesabı
/// `MonthIntervalTests`'te; burada ViewModel'in doğru ayı gözlemlemesi ve takvim işaretleri.
@MainActor
struct HistoryMonthBoundaryTests {
    private let store = InMemoryStore()
    private let exercises: FakeExerciseRepository
    private let workouts: FakeWorkoutRepository
    private let calendar: Calendar

    init() {
        exercises = FakeExerciseRepository(store: store)
        workouts = FakeWorkoutRepository(store: store)
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        self.calendar = calendar
    }

    private func newYork(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))
            ?? .distantPast
    }

    @Test func lastEveningOfTheMonthBelongsToThatMonthAcrossDst() async throws {
        let benchId = try await addLibraryExercise("Bench Press", to: exercises)
        let set = completedSet(weightKg: 60, reps: 5)
        let octoberLast = try await addFinishedWorkout(
            startedAt: newYork(10, 31, 23, 30), exerciseId: benchId, sets: [set], to: workouts)
        let novemberFirst = try await addFinishedWorkout(
            startedAt: newYork(11, 1, 0, 30), exerciseId: benchId, sets: [set], to: workouts)
        let novemberLast = try await addFinishedWorkout(
            startedAt: newYork(11, 30, 23, 30), exerciseId: benchId, sets: [set], to: workouts)
        try await addFinishedWorkout(startedAt: newYork(12, 1, 0), exerciseId: benchId, sets: [set], to: workouts)
        let viewModel = HistoryViewModel(repository: workouts, clock: .fixed(newYork(11, 15, 12)), calendar: calendar)
        var observation = Task { await viewModel.observeWorkouts() }
        defer { observation.cancel() }

        try await eventually { viewModel.uiState.workouts?.map(\.id) == [novemberLast, novemberFirst] }
        // Saat geri alındığı için Kasım 30 gün + 1 saat.
        #expect(viewModel.uiState.month.duration == 30 * 86_400 + 3_600)
        let days = viewModel.uiState.weeks.flatMap { $0 }.compactMap { $0 }
        #expect(days.count == 30)
        #expect(days.filter(\.hasWorkout).map(\.day) == [1, 30])
        #expect(days.filter(\.isToday).map(\.day) == [15])

        viewModel.onEvent(.previousMonthTapped)
        observation.cancel()
        observation = Task { await viewModel.observeWorkouts() }

        try await eventually { viewModel.uiState.workouts?.map(\.id) == [octoberLast] }
        let octoberDays = viewModel.uiState.weeks.flatMap { $0 }.compactMap { $0 }
        #expect(octoberDays.filter(\.hasWorkout).map(\.day) == [31])
    }
}
