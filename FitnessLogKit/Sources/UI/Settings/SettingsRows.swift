import SwiftUI

/// Ayarlar listesinin başlıklı bölümü. Tanımlayıcı başlığa verilir: `Section`'a verilen değiştirici her satıra
/// uygulanır ve satırların kendi tanımlayıcılarını ezerdi.
struct SettingsSection<Content: View>: View {
    let title: LocalizedStringKey
    let accessibilityIdentifier: String
    @ViewBuilder let content: Content

    var body: some View {
        Section {
            content
        } header: {
            Text(title, bundle: .module)
                .accessibilityIdentifier(accessibilityIdentifier)
        }
    }
}

/// Başlık, altında açıklama ve sağda anahtardan oluşan ayar satırı.
struct SettingsToggleRow: View {
    let title: LocalizedStringKey
    let description: LocalizedStringKey
    let isOn: Bool
    let accessibilityIdentifier: String
    let onChange: (Bool) -> Void

    var body: some View {
        Toggle(isOn: Binding(get: { isOn }, set: { onChange($0) })) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title, bundle: .module)
                Text(description, bundle: .module)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .tint(Palette.accent)
        .frame(minHeight: 44)
        .accessibilityIdentifier(accessibilityIdentifier)
    }
}
