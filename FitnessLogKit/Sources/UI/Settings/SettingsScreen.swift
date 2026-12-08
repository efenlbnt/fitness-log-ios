import SwiftUI

/// Ayarlar sekmesi; şimdilik yer tutucu (asıl içerik sonraki adımlarda).
struct SettingsScreen: View {
    var body: some View {
        ContentUnavailableView {
            Label {
                Text("placeholder.title", bundle: .module)
            } icon: {
                Image(systemName: AppTab.settings.systemImage)
            }
        } description: {
            Text("settings.placeholder", bundle: .module)
        }
        .screenBackground()
        .navigationTitle(AppTab.settings.title)
        .accessibilityIdentifier("settingsScreen")
    }
}

#Preview("Light") {
    NavigationStack { SettingsScreen() }
}

#Preview("Dark") {
    NavigationStack { SettingsScreen() }
        .preferredColorScheme(.dark)
}
