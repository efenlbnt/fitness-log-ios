import Domain

/// Kompozisyon kökü: uygulamanın bağımlılıklarını tek yerde kurar.
/// Repository'ler ve veritabanı sonraki adımlarda buraya eklenir.
@MainActor
final class AppContainer {
    let clock: AppClock

    init(clock: AppClock = .system) {
        self.clock = clock
    }
}
