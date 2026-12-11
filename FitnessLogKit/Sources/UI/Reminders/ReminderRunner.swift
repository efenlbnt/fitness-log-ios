import Domain
import Foundation
import OSLog

/// Hatırlatıcıları güncel tutan, uygulama ömrü boyunca tek çalıştırıcı (spec §10). `RescheduleReminders`'ı açılışta,
/// hatırlatıcı ayarı değişince, devam eden antrenman değişince (bugün başlatılan antrenman bugünün hatırlatıcısını
/// kaldırır) ve `timeChangeNotifications`'tan biri gelince (saat dilimi, gün dönümü, saat değişimi) çalıştırır.
/// DataLayer'a bağlı değildir; kompozisyon kökü kurar ve `run()`'ı uygulama açılışında başlatır.
public final class ReminderRunner: Sendable {
    private static let logger = Logger(subsystem: "com.efenlbnt.fitnesslog", category: "Reminder")

    private let settingsRepository: any SettingsRepository
    private let workoutRepository: any WorkoutRepository
    private let rescheduleReminders: RescheduleReminders
    private let calendar: Calendar
    private let notificationCenter: NotificationCenter
    private let timeChangeNotifications: [Notification.Name]
    private let readRetryDelay: Duration

    /// `calendar`: hatırlatıcı günleri ve saati bu takvimin saat dilimindedir (`.autoupdatingCurrent` sistemdeki
    /// değişikliği izler). `readRetryDelay`: devam eden antrenman gözlenemezse yeniden abone olmadan önceki bekleme.
    public init(
        settingsRepository: any SettingsRepository,
        workoutRepository: any WorkoutRepository,
        rescheduleReminders: RescheduleReminders,
        calendar: Calendar = .autoupdatingCurrent,
        notificationCenter: NotificationCenter = .default,
        timeChangeNotifications: [Notification.Name] = [.NSSystemTimeZoneDidChange],
        readRetryDelay: Duration = .seconds(60)
    ) {
        self.settingsRepository = settingsRepository
        self.workoutRepository = workoutRepository
        self.rescheduleReminders = rescheduleReminders
        self.calendar = calendar
        self.notificationCenter = notificationCenter
        self.timeChangeNotifications = timeChangeNotifications
        self.readRetryDelay = readRetryDelay
    }

    /// İptal edilene kadar çalışır. Çalıştırmalar çakışmaz; bir çalıştırma sırasında gelen tetikler ardından tek bir
    /// çalıştırmaya daha yol açar. Hata fırlatmaz: başarısız çalıştırma loglanır, sonraki tetik yeniden dener. Ana
    /// aktörde çalışmaz (`@concurrent`).
    @concurrent
    public func run() async {
        // `bufferingNewest(1)`: çalıştırma sürerken gelen tetikler tek bir bekleyen tetiğe katlanır.
        let (triggers, continuation) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.forwardReminderChanges(into: continuation) }
            group.addTask { await self.forwardActiveWorkoutChanges(into: continuation) }
            for name in timeChangeNotifications {
                group.addTask { await self.forwardNotifications(named: name, into: continuation) }
            }
            for await _ in triggers {
                await rescheduleLoggingFailure()
            }
            group.cancelAll()
        }
    }

    private func rescheduleLoggingFailure() async {
        do {
            try await rescheduleReminders(calendar: calendar)
        } catch {
            guard !Task.isCancelled else { return }
            Self.logger.error("Reminders could not be rescheduled: \(String(describing: error), privacy: .public)")
        }
    }

    /// İlk değer (açılış) ve hatırlatıcı ayarının her değişimi bir tetiktir.
    private func forwardReminderChanges(into triggers: AsyncStream<Void>.Continuation) async {
        var previous: ReminderSettings?
        for await reminder in settingsRepository.observeSettings().map(\.reminder) where reminder != previous {
            previous = reminder
            triggers.yield()
        }
    }

    /// Devam eden antrenmanın her değişimi (başlatma, bitirme, iptal) bir tetiktir; ilk değer değildir (açılış tetiği
    /// ayardan gelir). Gözlem hata verirse loglar, bekler ve yeniden abone olur.
    private func forwardActiveWorkoutChanges(into triggers: AsyncStream<Void>.Continuation) async {
        // Dış `nil`: henüz değer gelmedi.
        var previous: Int64??
        while !Task.isCancelled {
            do {
                for try await workout in workoutRepository.observeActiveWorkout() {
                    if let previousId = previous, previousId != workout?.id {
                        triggers.yield()
                    }
                    previous = .some(workout?.id)
                }
                return  // Gözlem bitti (ör. iptal).
            } catch {
                guard !Task.isCancelled else { return }
                Self.logger.error(
                    "Could not read the active workout: \(String(describing: error), privacy: .public)"
                )
                try? await Task.sleep(for: readRetryDelay)
            }
        }
    }

    private func forwardNotifications(
        named name: Notification.Name,
        into triggers: AsyncStream<Void>.Continuation
    ) async {
        for await _ in notificationCenter.notifications(named: name).map({ _ in () }) {
            triggers.yield()
        }
    }
}
