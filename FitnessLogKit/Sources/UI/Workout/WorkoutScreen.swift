import SwiftUI

/// Antrenman sekmesi; şimdilik yer tutucu (asıl içerik sonraki adımlarda).
struct WorkoutScreen: View {
    var body: some View {
        ContentUnavailableView {
            Label {
                Text("placeholder.title", bundle: .module)
            } icon: {
                Image(systemName: AppTab.workout.systemImage)
            }
        } description: {
            Text("workout.placeholder", bundle: .module)
        }
        .screenBackground()
        .navigationTitle(AppTab.workout.title)
        .accessibilityIdentifier("workoutScreen")
    }
}

#Preview("Light") {
    NavigationStack { WorkoutScreen() }
}

#Preview("Dark") {
    NavigationStack { WorkoutScreen() }
        .preferredColorScheme(.dark)
}
