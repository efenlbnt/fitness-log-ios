import Domain
import SwiftUI

/// Uygulamanın kök görünümü: her sekmenin kendi `NavigationStack`'i olan `TabView`.
///
/// Ayarları izler ve tümüne uygular: tema (`preferredColorScheme`, sheet'ler dahil pencerenin tamamı), ağırlık birimi
/// ve varsayılan dinlenme (`Environment`). İlk değer `SettingsRepository.current`'tan senkron okunur; ilk kare doğru
/// temayla çizilir (spec §10: açılışta tema yanıp sönmez).
public struct RootView: View {
    @State private var selection: AppTab = .workout
    @State private var settings: UserSettings
    private let dependencies: AppDependencies

    public init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        _settings = State(initialValue: dependencies.settingsRepository?.current ?? UserSettings())
    }

    public var body: some View {
        TabView(selection: $selection) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Tab(value: tab) {
                    NavigationStack {
                        screen(for: tab)
                            .restTimerBanner(dependencies.restTimer)
                    }
                } label: {
                    Label {
                        tab.title
                    } icon: {
                        Image(systemName: tab.systemImage)
                    }
                }
            }
        }
        .tint(Palette.accent)
        .accessibilityIdentifier("rootView")
        .environment(\.weightUnit, settings.weightUnit)
        .environment(\.defaultRestSec, settings.defaultRestSec)
        .preferredColorScheme(settings.theme.colorScheme)
        .task {
            guard let repository = dependencies.settingsRepository else { return }
            for await settings in repository.observeSettings() {
                self.settings = settings
            }
        }
    }

    @ViewBuilder
    private func screen(for tab: AppTab) -> some View {
        switch tab {
        case .workout: WorkoutScreen(dependencies: dependencies)
        case .exercises: ExercisesScreen(repository: dependencies.exerciseRepository)
        case .history: HistoryScreen(dependencies: dependencies)
        case .progress: ProgressScreen(dependencies: dependencies)
        case .settings: SettingsScreen(dependencies: dependencies)
        }
    }
}

extension AppTheme {
    /// `nil` = sistemin görünümü.
    fileprivate var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

#if DEBUG
    #Preview("Light") {
        RootView(dependencies: .preview)
    }

    #Preview("Dark") {
        RootView(dependencies: .preview)
            .preferredColorScheme(.dark)
    }

    #Preview("iPad · Light", traits: .fixedLayout(width: 1180, height: 820)) {
        RootView(dependencies: .preview(workoutRepository: .sample))
    }

    #Preview("Landscape phone · Dark", traits: .fixedLayout(width: 874, height: 402)) {
        RootView(dependencies: .preview(workoutRepository: .sample))
            .preferredColorScheme(.dark)
    }
#endif
