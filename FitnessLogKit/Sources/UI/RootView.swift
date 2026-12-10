import Domain
import SwiftUI

/// Uygulamanın kök görünümü: her sekmenin kendi `NavigationStack`'i olan `TabView`.
public struct RootView: View {
    @State private var selection: AppTab = .workout
    private let dependencies: AppDependencies

    public init(dependencies: AppDependencies) {
        self.dependencies = dependencies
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

#if DEBUG
    #Preview("Light") {
        RootView(dependencies: .preview)
    }

    #Preview("Dark") {
        RootView(dependencies: .preview)
            .preferredColorScheme(.dark)
    }
#endif
