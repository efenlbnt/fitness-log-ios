import Domain
import SwiftUI

/// Uygulamanın kök görünümü: her sekmenin kendi `NavigationStack`'i olan `TabView`.
public struct RootView: View {
    @State private var selection: AppTab = .workout
    private let exerciseRepository: any ExerciseRepository

    public init(exerciseRepository: any ExerciseRepository) {
        self.exerciseRepository = exerciseRepository
    }

    public var body: some View {
        TabView(selection: $selection) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Tab(value: tab) {
                    NavigationStack {
                        screen(for: tab)
                    }
                } label: {
                    Label {
                        tab.title
                    } icon: {
                        Image(systemName: tab.systemImage)
                    }
                }
                .accessibilityIdentifier(tab.accessibilityIdentifier)
            }
        }
        .tint(Palette.accent)
        .accessibilityIdentifier("rootView")
    }

    @ViewBuilder
    private func screen(for tab: AppTab) -> some View {
        switch tab {
        case .workout: WorkoutScreen()
        case .exercises: ExercisesScreen(repository: exerciseRepository)
        case .history: HistoryScreen()
        case .progress: ProgressScreen()
        case .settings: SettingsScreen()
        }
    }
}

#if DEBUG
    #Preview("Light") {
        RootView(exerciseRepository: PreviewExerciseRepository())
    }

    #Preview("Dark") {
        RootView(exerciseRepository: PreviewExerciseRepository())
            .preferredColorScheme(.dark)
    }
#endif
