import SwiftUI

/// Uygulamaya gömülen açık kaynak paket. Liste elle tutulur (kullanıcı kararı, Adım 09): bağımlılık eklenince veya
/// sürümü değişince buraya da işlenir. Lisans metni `Resources` içindeki dosyadan okunur; ağ yok.
struct OpenSourcePackage: Hashable, Identifiable {
    let name: String
    let version: String
    /// "MIT" gibi lisans adı.
    let licenseName: String
    /// `Resources` içindeki lisans dosyasının adı (`.txt` uzantısız).
    let licenseResource: String

    var id: String { name }

    /// Lisansın tam metni; dosya bulunamazsa boş.
    var licenseText: String {
        guard let url = Bundle.module.url(forResource: licenseResource, withExtension: "txt") else { return "" }
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    static let all = [
        OpenSourcePackage(name: "GRDB.swift", version: "7.12.1", licenseName: "MIT", licenseResource: "GRDB-LICENSE")
    ]
}

/// Açık kaynak lisansları listesi: paket adı, sürümü ve lisansı; dokununca lisans metni.
struct LicensesScreen: View {
    var packages = OpenSourcePackage.all

    var body: some View {
        List(packages) { package in
            NavigationLink {
                LicenseDetailScreen(package: package)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: package.name)
                        .font(.headline)
                    Text("licenses.package.subtitle \(package.version) \(package.licenseName)", bundle: .module)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
            .accessibilityIdentifier("licenses.package.\(package.name)")
        }
        .scrollContentBackground(.hidden)
        .readableContentWidth()
        .screenBackground()
        .navigationTitle(Text("settings.about.licenses", bundle: .module))
        .navigationBarTitleDisplayModeInline()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("licensesScreen")
    }
}

/// Bir paketin lisans metni.
struct LicenseDetailScreen: View {
    let package: OpenSourcePackage

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("licenses.package.subtitle \(package.version) \(package.licenseName)", bundle: .module)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(verbatim: package.licenseText)
                    .font(.footnote)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("licenses.text")
            }
            .frame(maxWidth: 720, alignment: .leading)
            .padding(16)
            .frame(maxWidth: .infinity)
        }
        .screenBackground()
        .navigationTitle(Text(verbatim: package.name))
        .navigationBarTitleDisplayModeInline()
    }
}

#if DEBUG
    #Preview("Licenses · Light") {
        NavigationStack { LicensesScreen() }
    }

    #Preview("Licenses · Dark") {
        NavigationStack { LicensesScreen() }
            .preferredColorScheme(.dark)
    }

    #Preview("License · Light") {
        NavigationStack { LicenseDetailScreen(package: OpenSourcePackage.all[0]) }
    }

    #Preview("License · Dark") {
        NavigationStack { LicenseDetailScreen(package: OpenSourcePackage.all[0]) }
            .preferredColorScheme(.dark)
    }
#endif
