import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// İlerleme: boş veri, okuma hatası, aralıkta veri yok, tek nokta, özet/grafik/rekor durumu, egzersiz ve aralık
/// seçimi, seçili egzersizin verisi kalmayınca.
/// Şimdi: 15 Aralık 2026 salı 12:00 (İstanbul); Türkçe takvimde hafta 14 Aralık pazartesi başlar.
@MainActor
struct ProgressViewModelTests {
    private let store = InMemoryStore()
    private let exercises: FakeExerciseRepository
    private let workouts: FakeWorkoutRepository

    init() {
        exercises = FakeExerciseRepository(store: store)
        workouts = FakeWorkoutRepository(store: store)
    }

    @Test func withoutFinishedWorkoutsShowsTheEmptyState() async throws {
        let viewModel = makeViewModel()
        #expect(viewModel.uiState.content == .loading)
        let observation = Task { await viewModel.observeWorkouts() }
        defer { observation.cancel() }

        try await eventually { viewModel.uiState.content == .empty }
    }

    @Test func finishedWorkoutsFillTheSummaryChartsAndRecords() async throws {
        let squat = try await addLibraryExercise("Squat", to: exercises)
        let bench = try await addLibraryExercise("Bench Press", to: exercises)
        let plank = try await addLibraryExercise("Plank", type: .duration, to: exercises)
        try await add(squat, istanbulDate(2026, 12, 1, hour: 7), weightKg: 120, reps: 5)
        let older = try await add(bench, istanbulDate(2026, 11, 20, hour: 7), weightKg: 90, reps: 5)
        let monday = try await add(bench, istanbulDate(2026, 12, 14, hour: 7), weightKg: 100, reps: 5)
        let tuesday = try await add(bench, istanbulDate(2026, 12, 15, hour: 7), weightKg: 80, reps: 10)
        try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 12, 15, hour: 9), exerciseId: plank,
            sets: [completedSet(durationSec: 60)], to: workouts)
        let viewModel = makeViewModel()
        let observation = Task { await viewModel.observeWorkouts() }
        defer { observation.cancel() }

        let overview = try await loadedOverview(viewModel)

        // Aynı gün iki antrenman: 3 antrenman, 2 farklı gün.
        #expect(overview.thisWeek == WeekSummary(workoutCount: 3, volumeKg: 1_300))
        #expect(overview.streak == WeeklyStreak(weeks: 0, daysThisWeek: 2, targetDays: 4))
        #expect(overview.weeklyVolumes.count == 12)
        #expect(overview.weeklyVolumes.last == WeekVolume(weekStart: istanbulDate(2026, 12, 14), volumeKg: 1_300))
        // Seçici görünen ada göre; süre egzersizi yok. Varsayılan seçim en son yapılan egzersiz.
        #expect(overview.exercises.map(\.displayName) == ["Bench Press", "Squat"])
        #expect(overview.selectedExerciseId == bench)
        #expect(overview.range == .threeMonths)
        #expect(overview.oneRepMaxHistory.map(\.workoutId) == [older, monday, tuesday])
        #expect(overview.oneRepMaxDomain == istanbulDate(2026, 9, 15)...istanbulDate(2026, 12, 15, hour: 12))
        // Rekorlar yalnız seçili egzersizin.
        let benchRecords = try #require(overview.records)
        #expect(benchRecords[.heaviestWeight].valueKg == 100)
        #expect(benchRecords[.heaviestWeight].workoutId == monday)
        #expect(abs(benchRecords[.estimatedOneRepMax].valueKg - 100 * (1 + 5.0 / 30)) < 1e-9)
        #expect(benchRecords[.workoutVolume].valueKg == 800)
        #expect(benchRecords[.workoutVolume].workoutId == tuesday)
    }

    @Test func selectingAnExerciseAndARangeChangesTheOneRepMaxSeries() async throws {
        let bench = try await addLibraryExercise("Bench Press", to: exercises)
        let squat = try await addLibraryExercise("Squat", to: exercises)
        let lastYear = try await add(bench, istanbulDate(2025, 10, 1, hour: 7), weightKg: 70, reps: 5)
        let september = try await add(bench, istanbulDate(2026, 9, 1, hour: 7), weightKg: 80, reps: 5)
        let november = try await add(bench, istanbulDate(2026, 11, 20, hour: 7), weightKg: 90, reps: 5)
        let squatWorkout = try await add(squat, istanbulDate(2026, 12, 1, hour: 7), weightKg: 120, reps: 5)
        let viewModel = makeViewModel()
        let observation = Task { await viewModel.observeWorkouts() }
        defer { observation.cancel() }
        _ = try await loadedOverview(viewModel)

        viewModel.onEvent(.exerciseSelected(bench))
        #expect(try currentOverview(viewModel).oneRepMaxHistory.map(\.workoutId) == [november])

        viewModel.onEvent(.rangeSelected(.month))
        #expect(try currentOverview(viewModel).oneRepMaxHistory.map(\.workoutId) == [november])
        #expect(try currentOverview(viewModel).oneRepMaxDomain.lowerBound == istanbulDate(2026, 11, 15))

        viewModel.onEvent(.rangeSelected(.year))
        #expect(try currentOverview(viewModel).oneRepMaxHistory.map(\.workoutId) == [september, november])

        viewModel.onEvent(.rangeSelected(.all))
        let all = try currentOverview(viewModel)
        #expect(all.range == .all)
        #expect(all.oneRepMaxHistory.map(\.workoutId) == [lastYear, september, november])
        #expect(all.oneRepMaxDomain.lowerBound == istanbulDate(2025, 10, 1, hour: 7))

        viewModel.onEvent(.exerciseSelected(squat))
        let squatOverview = try currentOverview(viewModel)
        #expect(squatOverview.selectedExerciseId == squat)
        #expect(squatOverview.oneRepMaxHistory.map(\.workoutId) == [squatWorkout])
        #expect(squatOverview.records?.heaviestWeight.valueKg == 120)
        #expect(squatOverview.records?.heaviestWeight.workoutId == squatWorkout)

        // Seçili aralıkta nokta kalmadı: seri boş, egzersizin daha eski verisi olduğu için seçim korunur.
        viewModel.onEvent(.exerciseSelected(bench))
        viewModel.onEvent(.rangeSelected(.month))
        try await workouts.deleteWorkout(id: november)
        try await eventually { (try? currentOverview(viewModel).oneRepMaxHistory.isEmpty) == true }
        #expect(try currentOverview(viewModel).selectedExerciseId == bench)
    }

    @Test func whenTheSelectedExerciseHasNoDataLeftTheMostRecentExerciseIsSelected() async throws {
        let bench = try await addLibraryExercise("Bench Press", to: exercises)
        let squat = try await addLibraryExercise("Squat", to: exercises)
        try await add(bench, istanbulDate(2026, 12, 10, hour: 7), weightKg: 100, reps: 5)
        let squatWorkout = try await add(squat, istanbulDate(2026, 12, 1, hour: 7), weightKg: 120, reps: 5)
        let viewModel = makeViewModel()
        let observation = Task { await viewModel.observeWorkouts() }
        defer { observation.cancel() }
        _ = try await loadedOverview(viewModel)
        viewModel.onEvent(.exerciseSelected(squat))
        #expect(try currentOverview(viewModel).selectedExerciseId == squat)

        try await workouts.deleteWorkout(id: squatWorkout)

        try await eventually { (try? currentOverview(viewModel).exercises.count) == 1 }
        let overview = try currentOverview(viewModel)
        #expect(overview.selectedExerciseId == bench)
        #expect(overview.records?.heaviestWeight.valueKg == 100)
    }

    @Test func withoutWeightRepsExercisesThereIsNothingToSelect() async throws {
        let plank = try await addLibraryExercise("Plank", type: .duration, to: exercises)
        try await addFinishedWorkout(
            startedAt: istanbulDate(2026, 12, 15, hour: 7), exerciseId: plank,
            sets: [completedSet(durationSec: 60)], to: workouts)
        let viewModel = makeViewModel()
        let observation = Task { await viewModel.observeWorkouts() }
        defer { observation.cancel() }

        let overview = try await loadedOverview(viewModel)

        #expect(overview.thisWeek.workoutCount == 1)
        #expect(overview.exercises.isEmpty)
        #expect(overview.selectedExerciseId == nil)
        #expect(overview.oneRepMaxHistory.isEmpty)
        #expect(overview.records == nil)
    }

    @Test func readFailureBeforeAnyValueShowsTheErrorState() async throws {
        let failing = StubWorkoutRepository(base: workouts)
        failing.setFailsFinishedWorkoutsRead(true)
        let viewModel = ProgressViewModel(
            repository: failing, clock: .fixed(istanbulDate(2026, 12, 15, hour: 12)), calendar: historyCalendar(),
            locale: Locale(identifier: "tr_TR"))

        await viewModel.observeWorkouts()

        #expect(viewModel.uiState.content == .loadFailed)
    }

    @Test func dataOnlyOutsideTheRangeKeepsRecordsButLeavesTheSeriesAndThisWeekEmpty() async throws {
        let bench = try await addLibraryExercise("Bench Press", to: exercises)
        let lastYear = try await add(bench, istanbulDate(2025, 6, 1, hour: 7), weightKg: 100, reps: 5)
        let viewModel = makeViewModel()
        let observation = Task { await viewModel.observeWorkouts() }
        defer { observation.cancel() }

        let overview = try await loadedOverview(viewModel)

        #expect(overview.thisWeek == WeekSummary(workoutCount: 0, volumeKg: 0))
        #expect(overview.streak == WeeklyStreak(weeks: 0, daysThisWeek: 0, targetDays: 4))
        #expect(overview.weeklyVolumes.map(\.volumeKg) == Array(repeating: 0, count: 12))
        #expect(overview.selectedExerciseId == bench)
        #expect(overview.oneRepMaxHistory.isEmpty)
        // Boş seride eksen aralığın başından şimdiye.
        #expect(overview.oneRepMaxDomain == istanbulDate(2026, 9, 15)...istanbulDate(2026, 12, 15, hour: 12))
        #expect(overview.records?.heaviestWeight.workoutId == lastYear)

        viewModel.onEvent(.rangeSelected(.all))
        #expect(try currentOverview(viewModel).oneRepMaxHistory.map(\.workoutId) == [lastYear])
    }

    @Test func singleWorkoutGivesASinglePointOnTheRangeAxis() async throws {
        let bench = try await addLibraryExercise("Bench Press", to: exercises)
        let only = try await add(bench, istanbulDate(2026, 12, 14, hour: 7), weightKg: 100, reps: 1)
        let viewModel = makeViewModel()
        let observation = Task { await viewModel.observeWorkouts() }
        defer { observation.cancel() }

        let overview = try await loadedOverview(viewModel)

        let point = OneRepMaxPoint(workoutId: only, date: istanbulDate(2026, 12, 14, hour: 7), oneRepMaxKg: 100)
        #expect(overview.oneRepMaxHistory == [point])
        #expect(overview.oneRepMaxDomain == istanbulDate(2026, 9, 15)...istanbulDate(2026, 12, 15, hour: 12))
        // Tümü'nde eksen tek noktadan şimdiye.
        viewModel.onEvent(.rangeSelected(.all))
        let all = try currentOverview(viewModel)
        #expect(all.oneRepMaxDomain == istanbulDate(2026, 12, 14, hour: 7)...istanbulDate(2026, 12, 15, hour: 12))
        #expect(all.records?.estimatedOneRepMax.valueKg == 100)
    }

    // MARK: - Yardımcılar

    /// Seri hedefi ayardan gelir; değişince seri yeniden hesaplanır.
    @Test func streakFollowsTheTargetSetting() async throws {
        let bench = try await addLibraryExercise("Bench Press", to: exercises)
        // Geçen hafta 2 farklı gün, bu hafta 2 farklı gün.
        for day in [7, 8, 14, 15] {
            try await add(bench, istanbulDate(2026, 12, day, hour: 7), weightKg: 100, reps: 5)
        }
        let settings = FakeSettingsRepository(initial: UserSettings(weeklyStreakTargetDays: 2))
        let viewModel = makeViewModel(settings: settings)
        let observation = Task { await viewModel.observeWorkouts() }
        let settingsObservation = Task { await viewModel.observeSettings() }
        defer {
            observation.cancel()
            settingsObservation.cancel()
        }

        #expect(try await loadedOverview(viewModel).streak == WeeklyStreak(weeks: 2, daysThisWeek: 2, targetDays: 2))

        settings.setWeeklyStreakTargetDays(3)
        try await eventually { (try? currentOverview(viewModel))?.streak.targetDays == 3 }
        #expect(try currentOverview(viewModel).streak == WeeklyStreak(weeks: 0, daysThisWeek: 2, targetDays: 3))
    }

    private func makeViewModel(settings: FakeSettingsRepository? = nil) -> ProgressViewModel {
        ProgressViewModel(
            repository: workouts, clock: .fixed(istanbulDate(2026, 12, 15, hour: 12)), settingsRepository: settings,
            calendar: historyCalendar(), locale: Locale(identifier: "tr_TR"))
    }

    @discardableResult
    private func add(_ exerciseId: Int64, _ startedAt: Date, weightKg: Double, reps: Int) async throws -> Int64 {
        try await addFinishedWorkout(
            startedAt: startedAt, exerciseId: exerciseId, sets: [completedSet(weightKg: weightKg, reps: reps)],
            to: workouts)
    }

    private func loadedOverview(_ viewModel: ProgressViewModel) async throws -> ProgressOverviewUi {
        try await eventually { (try? currentOverview(viewModel)) != nil }
        return try currentOverview(viewModel)
    }
}

private struct NotLoaded: Error {}

@MainActor
private func currentOverview(_ viewModel: ProgressViewModel) throws -> ProgressOverviewUi {
    guard case .loaded(let overview) = viewModel.uiState.content else { throw NotLoaded() }
    return overview
}
