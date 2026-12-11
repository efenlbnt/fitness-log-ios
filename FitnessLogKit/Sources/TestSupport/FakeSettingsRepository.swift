import Domain
import Synchronization

/// `SettingsRepository`'nin bellek içi fake'i; sözleşme protokolün doc-comment'indedir. Coerce kuralı gerçek
/// depoyla aynıdır (`UserSettings.coerced()`).
public final class FakeSettingsRepository: SettingsRepository {
    private struct State {
        var settings: UserSettings
        var nextId = 0
        var continuations: [Int: AsyncStream<UserSettings>.Continuation] = [:]
    }

    private let state: Mutex<State>

    /// `initial` sınıra çekilerek saklanır.
    public init(initial: UserSettings = UserSettings()) {
        state = Mutex(State(settings: initial.coerced()))
    }

    public var current: UserSettings {
        state.withLock { $0.settings }
    }

    public func observeSettings() -> AsyncStream<UserSettings> {
        let (stream, continuation) = AsyncStream<UserSettings>.makeStream()
        let id = state.withLock { state in
            continuation.yield(state.settings)
            let id = state.nextId
            state.nextId += 1
            state.continuations[id] = continuation
            return id
        }
        // Ayrı görevde kaldırılır; gerekçe için bkz. `InMemoryStore.observe`.
        continuation.onTermination = { [weak self] _ in
            Task { self?.state.withLock { _ = $0.continuations.removeValue(forKey: id) } }
        }
        return stream
    }

    public func setWeightUnit(_ unit: WeightUnit) {
        update { $0.weightUnit = unit }
    }

    public func setTheme(_ theme: AppTheme) {
        update { $0.theme = theme }
    }

    public func setDefaultRestSec(_ seconds: Int) {
        update { $0.defaultRestSec = seconds }
    }

    public func setWeeklyStreakTargetDays(_ days: Int) {
        update { $0.weeklyStreakTargetDays = days }
    }

    public func updateReminder(_ transform: (ReminderSettings) -> ReminderSettings) {
        update { $0.reminder = transform($0.reminder) }
    }

    private func update(_ change: (inout UserSettings) -> Void) {
        state.withLock { state in
            var new = state.settings
            change(&new)
            new = new.coerced()
            guard new != state.settings else { return }
            state.settings = new
            for continuation in state.continuations.values {
                continuation.yield(new)
            }
        }
    }
}
