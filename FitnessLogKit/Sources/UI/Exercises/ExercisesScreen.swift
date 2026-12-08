import SwiftUI

/// Egzersizler sekmesi; şimdilik yer tutucu (asıl içerik sonraki adımlarda).
struct ExercisesScreen: View {
    var body: some View {
        ContentUnavailableView {
            Label {
                Text("placeholder.title", bundle: .module)
            } icon: {
                Image(systemName: AppTab.exercises.systemImage)
            }
        } description: {
            Text("exercises.placeholder", bundle: .module)
        }
        .screenBackground()
        .navigationTitle(AppTab.exercises.title)
        .accessibilityIdentifier("exercisesScreen")
    }
}

#Preview("Light") {
    NavigationStack { ExercisesScreen() }
}

#Preview("Dark") {
    NavigationStack { ExercisesScreen() }
        .preferredColorScheme(.dark)
}
