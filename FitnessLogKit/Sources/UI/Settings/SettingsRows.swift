import SwiftUI

#if canImport(UIKit)
    import UIKit
#endif

/// Ayarlar listesinin başlıklı bölümü; isteğe bağlı açıklama altta. Tanımlayıcı başlığa verilir: `Section`'a verilen
/// değiştirici her satıra uygulanır ve satırların kendi tanımlayıcılarını ezerdi.
struct SettingsSection<Content: View>: View {
    let title: LocalizedStringKey
    let accessibilityIdentifier: String
    var footer: LocalizedStringKey?
    @ViewBuilder let content: Content

    var body: some View {
        Section {
            content
        } header: {
            Text(title, bundle: .module)
                .accessibilityIdentifier(accessibilityIdentifier)
        } footer: {
            if let footer {
                Text(footer, bundle: .module)
            }
        }
    }
}

/// Uygulamanın sistem Ayarları sayfası (dil, bildirim ve sağlık izni); `swift test`'in derlendiği macOS'ta yok.
var appSettingsURL: URL? {
    #if canImport(UIKit)
        URL(string: UIApplication.openSettingsURLString)
    #else
        nil
    #endif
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
