import Foundation

/// Hatırlatıcıları güncel ayar, saat ve saat dilimine göre yeniden kurar (spec §10): önümüzdeki
/// `ReminderSchedule.windowDays` günün seçili günleri için tekil bildirimler; bugün antrenman başlatıldıysa bugününki
/// yok. Hatırlatıcı kapalıysa (veya gün yoksa) bekleyenleri kaldırır; bildirim izni yoksa sessizce hiçbir şey yapmaz.
public struct RescheduleReminders: Sendable {
    private let settingsRepository: any SettingsRepository
    private let scheduler: any ReminderScheduler
    private let hasWorkoutOnDate: HasWorkoutOnDate
    private let clock: AppClock

    public init(
        settingsRepository: any SettingsRepository,
        workoutRepository: any WorkoutRepository,
        scheduler: any ReminderScheduler,
        clock: AppClock
    ) {
        self.settingsRepository = settingsRepository
        self.scheduler = scheduler
        self.hasWorkoutOnDate = HasWorkoutOnDate(workoutRepository: workoutRepository)
        self.clock = clock
    }

    /// Antrenmanlar okunamazsa hata fırlatır ve bekleyen hatırlatıcılar değişmez.
    public func callAsFunction(calendar: Calendar) async throws {
        let reminder = settingsRepository.current.reminder
        guard reminder.isEnabled, !reminder.days.isEmpty else {
            await scheduler.replaceReminders(at: [])
            return
        }
        guard await scheduler.authorizationStatus() == .authorized else { return }
        let now = clock.now()
        let dates = ReminderSchedule.reminderDates(
            now: now,
            calendar: calendar,
            reminder: reminder,
            skipToday: try await hasWorkoutOnDate(now, calendar: calendar)
        )
        await scheduler.replaceReminders(at: dates)
    }
}
