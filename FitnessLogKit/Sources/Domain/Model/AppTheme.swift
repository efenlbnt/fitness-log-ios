/// Uygulamanın görünümü (spec §10). Android'deki dinamik renk ayarının iOS'ta karşılığı yok.
public enum AppTheme: String, Sendable, Hashable, CaseIterable {
    case system
    case light
    case dark
}
