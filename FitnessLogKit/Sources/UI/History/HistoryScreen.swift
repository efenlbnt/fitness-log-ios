import SwiftUI

/// Geçmiş sekmesi; şimdilik yer tutucu (asıl içerik sonraki adımlarda).
struct HistoryScreen: View {
    var body: some View {
        ContentUnavailableView {
            Label {
                Text("placeholder.title", bundle: .module)
            } icon: {
                Image(systemName: AppTab.history.systemImage)
            }
        } description: {
            Text("history.placeholder", bundle: .module)
        }
        .screenBackground()
        .navigationTitle(AppTab.history.title)
        .accessibilityIdentifier("historyScreen")
    }
}

#Preview("Light") {
    NavigationStack { HistoryScreen() }
}

#Preview("Dark") {
    NavigationStack { HistoryScreen() }
        .preferredColorScheme(.dark)
}
