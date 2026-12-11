import Domain
import SwiftUI

/// Ağırlık birimi: kg / lb (spec §10). Seçim tüm ekranlara kökteki `weightUnit` ortam değeriyle yansır.
struct UnitsSection: View {
    let unit: WeightUnit
    let onEvent: (SettingsUiEvent) -> Void

    var body: some View {
        SettingsSection(title: "settings.units.section", accessibilityIdentifier: "settings.units.section") {
            Picker(selection: Binding(get: { unit }, set: { onEvent(.weightUnitSelected($0)) })) {
                ForEach(WeightUnit.allCases, id: \.self) { unit in
                    Text(verbatim: unit.symbol)
                        .accessibilityIdentifier("settings.unit.\(unit.rawValue)")
                        .tag(unit)
                }
            } label: {
                Text("settings.units.title", bundle: .module)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("settings.unit.picker")
        }
    }
}

/// Tema: Sistem / Açık / Koyu (spec §10).
struct AppearanceSection: View {
    let theme: AppTheme
    let onEvent: (SettingsUiEvent) -> Void

    var body: some View {
        SettingsSection(title: "settings.appearance.section", accessibilityIdentifier: "settings.appearance.section") {
            Picker(selection: Binding(get: { theme }, set: { onEvent(.themeSelected($0)) })) {
                ForEach(AppTheme.allCases, id: \.self) { theme in
                    Text(LocalizedStringKey(theme.titleKey), bundle: .module)
                        .accessibilityIdentifier("settings.theme.\(theme.rawValue)")
                        .tag(theme)
                }
            } label: {
                Text("settings.theme.title", bundle: .module)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("settings.theme.picker")
        }
    }
}

extension AppTheme {
    /// String Catalog anahtarı: "settings.theme.system" vb.
    fileprivate var titleKey: String { "settings.theme.\(rawValue)" }
}

/// Uygulama dili: iOS'un uygulama başına dil ayarı (spec §10 `[iOS]` kararı); satır sistem Ayarları'nı açar.
struct LanguageSection: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale

    var body: some View {
        SettingsSection(
            title: "settings.language.section",
            accessibilityIdentifier: "settings.language.section",
            footer: "settings.language.footer"
        ) {
            Button {
                if let appSettingsURL { openURL(appSettingsURL) }
            } label: {
                LabeledContent {
                    HStack(spacing: 8) {
                        Text(verbatim: languageName)
                        Image(systemName: "arrow.up.forward.app")
                            .accessibilityHidden(true)
                    }
                } label: {
                    Text("settings.language.title", bundle: .module)
                }
                .frame(minHeight: 44)
            }
            // Satır metni vurgu renginde değil, ayar satırı gibi görünsün.
            .tint(.primary)
            .accessibilityHint(Text("settings.language.hint", bundle: .module))
            .accessibilityIdentifier("settings.language")
        }
    }

    /// Uygulamanın şu anki dili kendi dilinde: "Türkçe", "English".
    private var languageName: String {
        guard let code = locale.language.languageCode?.identifier else { return "" }
        return locale.localizedString(forLanguageCode: code)?.capitalized(with: locale) ?? code
    }
}

/// Varsayılan dinlenme ve haftalık seri hedefi (spec §5, §8, §10).
struct WorkoutPreferencesSection: View {
    let defaultRestSec: Int
    let weeklyStreakTargetDays: Int
    let onEvent: (SettingsUiEvent) -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        SettingsSection(
            title: "settings.workout.section",
            accessibilityIdentifier: "settings.workout.section",
            footer: "settings.defaultRest.footer"
        ) {
            Picker(selection: Binding(get: { defaultRestSec }, set: { onEvent(.defaultRestSelected($0)) })) {
                ForEach(UserSettings.defaultRestOptions, id: \.self) { seconds in
                    Text(verbatim: restText(seconds)).tag(seconds)
                }
            } label: {
                Text("settings.defaultRest.title", bundle: .module)
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)
            .accessibilityIdentifier("settings.defaultRest")
            Stepper(
                value: Binding(get: { weeklyStreakTargetDays }, set: { onEvent(.weeklyStreakTargetChanged($0)) }),
                in: WeeklyProgress.streakTargetDaysRange
            ) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("settings.streakTarget.title", bundle: .module)
                    Text("settings.streakTarget.value \(weeklyStreakTargetDays)", bundle: .module)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .frame(minHeight: 44)
            .accessibilityIdentifier("settings.streakTarget")
        }
    }

    /// "Kapalı" veya locale'li süre: "1 dk 30 sn", "1 min, 30 sec".
    private func restText(_ seconds: Int) -> String {
        guard seconds > 0 else { return localized("settings.defaultRest.off") }
        return Duration.seconds(seconds)
            .formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated).locale(locale))
    }
}

/// CSV dışa aktarma (spec §10); dosya hazırlanırken satır devre dışı ve ilerleme gösterir.
struct DataSection: View {
    let isExporting: Bool
    let onEvent: (SettingsUiEvent) -> Void

    var body: some View {
        SettingsSection(
            title: "settings.data.section",
            accessibilityIdentifier: "settings.data.section",
            footer: "settings.export.footer"
        ) {
            Button {
                onEvent(.exportTapped)
            } label: {
                HStack {
                    Label {
                        Text("settings.export.title", bundle: .module)
                    } icon: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    Spacer()
                    if isExporting {
                        ProgressView()
                    }
                }
                .frame(minHeight: 44)
            }
            .disabled(isExporting)
            .accessibilityIdentifier("settings.export")
        }
    }
}

/// Sürüm, GitHub bağlantısı ve açık kaynak lisansları (spec §10).
struct AboutSection: View {
    /// "1.0 (1)"; boşsa "—".
    let appVersion: String

    private static let gitHubURL = URL(string: "https://github.com/efenlbnt/fitness-log-ios")

    var body: some View {
        SettingsSection(title: "settings.about.section", accessibilityIdentifier: "settings.about.section") {
            LabeledContent {
                Text(verbatim: appVersion.isEmpty ? "—" : appVersion)
                    .monospacedDigit()
            } label: {
                Text("settings.about.version", bundle: .module)
            }
            .frame(minHeight: 44)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("settings.about.version")
            if let url = Self.gitHubURL {
                Link(destination: url) {
                    LabeledContent {
                        Image(systemName: "arrow.up.forward")
                            .accessibilityHidden(true)
                    } label: {
                        Text("settings.about.github", bundle: .module)
                    }
                    .frame(minHeight: 44)
                }
                .tint(.primary)
                .accessibilityIdentifier("settings.about.github")
            }
            NavigationLink {
                LicensesScreen()
            } label: {
                Text("settings.about.licenses", bundle: .module)
                    .frame(minHeight: 44)
            }
            .accessibilityIdentifier("settings.about.licenses")
        }
    }
}
