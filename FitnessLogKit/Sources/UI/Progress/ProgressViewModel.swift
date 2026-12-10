import Domain
import Foundation
import Observation

/// İlerleme sekmesinin ViewModel'i: haftalık özet ve hacim grafiği, seçili egzersizin 1RM grafiği ve
/// rekorları (spec §8). Hepsi bitmiş antrenmanların gözlenen listesinden, bellekte, domain'in saf hesaplarıyla.
///
/// Kullanıcı seçene kadar 1RM grafiğinin egzersizi en son yapılan egzersizdir; seçilen egzersizin verisi kalmazsa
/// (ör. antrenmanları silindi) seçim yine bu varsayılana döner.
@MainActor
@Observable
final class ProgressViewModel {
    /// `nil`: henüz okunmadı.
    private var workouts: [Workout]?
    private var loadFailed = false
    /// Kullanıcının seçtiği egzersiz; `nil` = varsayılan.
    private var selectedExerciseId: Int64?
    private var range: ProgressRange = .threeMonths

    private let repository: any WorkoutRepository
    private let clock: AppClock
    private let calendar: Calendar
    private let locale: Locale

    /// - Parameters:
    ///   - calendar: Gün ve hafta sınırlarının saat dilimi ve haftanın ilk günü bundan okunur.
    ///   - locale: Egzersiz adlarının dili ve sıralaması.
    init(repository: any WorkoutRepository, clock: AppClock, calendar: Calendar = .current, locale: Locale = .current) {
        self.repository = repository
        self.clock = clock
        self.calendar = calendar
        self.locale = locale
    }

    var uiState: ProgressUiState {
        guard let workouts else { return ProgressUiState(content: loadFailed ? .loadFailed : .loading) }
        guard !workouts.isEmpty else { return ProgressUiState(content: .empty) }
        return ProgressUiState(content: .loaded(overview(of: workouts)))
    }

    func onEvent(_ event: ProgressUiEvent) {
        switch event {
        case .exerciseSelected(let id): selectedExerciseId = id
        case .rangeSelected(let range): self.range = range
        }
    }

    /// Bitmiş antrenmanları izler; çağıran görev iptal edilince döner (görünümün `.task`'ında çağrılır).
    func observeWorkouts() async {
        do {
            for try await workouts in repository.observeFinishedWorkouts() {
                guard !Task.isCancelled else { return }
                self.workouts = workouts
            }
        } catch {
            // Okuma hatası: son gelen değer kalır; hiç gelmediyse hata gösterilir.
            if !Task.isCancelled, workouts == nil { loadFailed = true }
        }
    }

    private func overview(of workouts: [Workout]) -> ProgressOverviewUi {
        let now = clock.now()
        // En son yapılan önce: varsayılan seçim ilk egzersizdir.
        let recent = PersonalRecords.exercises(in: workouts)
        let exerciseId =
            selectedExerciseId.flatMap { id in recent.contains { $0.id == id } ? id : nil } ?? recent.first?.id
        let exercises = recent.map { ProgressExerciseUi(id: $0.id, displayName: $0.displayName(for: locale)) }
            .sorted {
                $0.displayName.compare($1.displayName, options: [], range: nil, locale: locale) == .orderedAscending
            }
        let start = range.startDate(today: now, calendar: calendar)
        let history = exerciseId.map { OneRepMaxPoint.history(in: workouts, exerciseId: $0, from: start) } ?? []
        return ProgressOverviewUi(
            thisWeek: WeeklyProgress.thisWeek(of: workouts, now: now, calendar: calendar),
            streak: WeeklyProgress.streak(of: workouts, now: now, calendar: calendar),
            weeklyVolumes: WeeklyProgress.volumes(of: workouts, now: now, calendar: calendar),
            exercises: exercises,
            selectedExerciseId: exerciseId,
            range: range,
            oneRepMaxHistory: history,
            // Gelecekte başlamış antrenman da (saat değişimi) eksende kalsın.
            oneRepMaxDomain: (start ?? history.first?.date ?? now)...max(now, history.last?.date ?? now),
            records: exerciseId.flatMap { PersonalRecords.all(in: workouts)[$0] }
        )
    }
}
