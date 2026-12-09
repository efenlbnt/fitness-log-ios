import Domain
import Foundation
import Observation

/// Devam eden antrenman yokken gösterilen başlat ekranının durumu (rutin kartları Adım 05'te).
struct WorkoutStartUiState: Equatable {
    /// Başlatma sürüyor; düğme ikinci kez basılamaz.
    var isStarting = false
    /// Başlatma başarısız olduysa genel hata mesajı; gösterilince `.messageShown(id:)` gönderilir.
    var errorMessageId: Int?
}

enum WorkoutStartUiEvent {
    case startTapped
    case messageShown(id: Int)
}

/// Başlat ekranının ViewModel'i. Başlayan antrenman veritabanından gelir; ekran geçişini aktif antrenmanı izleyen
/// `ActiveWorkoutViewModel` yapar.
@MainActor
@Observable
final class WorkoutStartViewModel {
    private(set) var uiState = WorkoutStartUiState()

    @ObservationIgnored private(set) var startTask: Task<Void, Never>?
    private var nextMessageId = 0
    private let startWorkout: StartWorkout
    private let notificationScheduler: any RestNotificationScheduler

    init(
        repository: any WorkoutRepository,
        clock: AppClock,
        notificationScheduler: any RestNotificationScheduler
    ) {
        startWorkout = StartWorkout(repository: repository, clock: clock)
        self.notificationScheduler = notificationScheduler
    }

    func onEvent(_ event: WorkoutStartUiEvent) {
        switch event {
        case .startTapped:
            start()
        case .messageShown(let id):
            if uiState.errorMessageId == id { uiState.errorMessageId = nil }
        }
    }

    private func start() {
        guard !uiState.isStarting else { return }
        uiState.isStarting = true
        startTask = Task {
            // Bildirim izni ilk başlatta sorulur (sonra no-op); reddedilse de antrenman başlar.
            await notificationScheduler.requestAuthorizationIfNeeded()
            do {
                _ = try await startWorkout()
            } catch {
                uiState.errorMessageId = nextMessageId
                nextMessageId += 1
            }
            uiState.isStarting = false
        }
    }
}
