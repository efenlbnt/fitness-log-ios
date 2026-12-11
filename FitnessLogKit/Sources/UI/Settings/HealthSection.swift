import SwiftUI

#if canImport(UIKit)
    import UIKit
#endif

/// Ayarlar'daki Apple Sağlık bölümü: senkron anahtarı ve gerekirse "İzin gerekli" kartı (spec §9 "Ayarlar UI").
struct HealthSection: View {
    let state: HealthSectionUi
    let onEvent: (SettingsUiEvent) -> Void

    var body: some View {
        SettingsSection(title: "settings.health.section", accessibilityIdentifier: "settings.health.section") {
            SettingsToggleRow(
                title: "settings.health.sync.title",
                description: "settings.health.sync.description",
                isOn: state.isSyncEnabled,
                accessibilityIdentifier: "settings.health.toggle"
            ) { onEvent(.healthSyncToggled($0)) }
            if let card = state.permissionCard {
                HealthPermissionCardView(card: card) { onEvent(.grantHealthPermissionTapped) }
            }
        }
    }
}

/// Senkron açık ama yazma izni yokken: izin henüz sorulmadıysa "İzin ver", reddedildiyse sistem Ayarları'na giden
/// yol ve "Ayarlar'ı aç".
private struct HealthPermissionCardView: View {
    let card: HealthPermissionCard
    let onGrant: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                Text("settings.health.permission.title", bundle: .module)
                    .font(.subheadline.weight(.semibold))
            } icon: {
                // Yanındaki metin aynı şeyi söyler.
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
            }
            switch card {
            case .request:
                message("settings.health.permission.request.message")
                actionButton(
                    "settings.health.permission.grant", identifier: "settings.health.grantPermission", action: onGrant)
            case .openSettings:
                message("settings.health.permission.denied.message")
                if let appSettingsURL {
                    actionButton(
                        "settings.health.permission.openSettings", identifier: "settings.health.openSettings"
                    ) { openURL(appSettingsURL) }
                }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settings.health.permissionCard")
    }

    private func message(_ key: LocalizedStringKey) -> some View {
        Text(key, bundle: .module)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func actionButton(
        _ key: LocalizedStringKey, identifier: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(key, bundle: .module)
                .font(.subheadline.weight(.semibold))
        }
        .buttonStyle(.borderedProminent)
        // Büyük kontrol boyutu sistem düğmesini en az 44 pt yüksekliğe getirir.
        .controlSize(.large)
        .tint(Palette.accent)
        // Varsayılan beyaz yazı koyu moddaki açık vurgu zemininde okunmuyor.
        .foregroundStyle(Palette.onAccent)
        .accessibilityIdentifier(identifier)
    }

    /// Uygulamanın sistem Ayarları sayfası; `swift test`'in derlendiği macOS'ta yok.
    private var appSettingsURL: URL? {
        #if canImport(UIKit)
            URL(string: UIApplication.openSettingsURLString)
        #else
            nil
        #endif
    }
}
