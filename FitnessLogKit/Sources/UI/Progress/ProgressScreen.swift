import SwiftUI

/// İlerleme sekmesi; şimdilik yer tutucu (asıl içerik sonraki adımlarda).
struct ProgressScreen: View {
    var body: some View {
        ContentUnavailableView {
            Label {
                Text("placeholder.title", bundle: .module)
            } icon: {
                Image(systemName: AppTab.progress.systemImage)
            }
        } description: {
            Text("progress.placeholder", bundle: .module)
        }
        .screenBackground()
        .navigationTitle(AppTab.progress.title)
        .accessibilityIdentifier("progressScreen")
    }
}

#Preview("Light") {
    NavigationStack { ProgressScreen() }
}

#Preview("Dark") {
    NavigationStack { ProgressScreen() }
        .preferredColorScheme(.dark)
}
