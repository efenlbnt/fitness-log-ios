import Domain
import SwiftUI

/// Ayarlar sekmesi; şimdilik yer tutucu (asıl içerik sonraki adımlarda). Debug derlemesinde altta "Geliştirici"
/// bölümü de görünür.
struct SettingsScreen: View {
    let dependencies: AppDependencies

    var body: some View {
        VStack(spacing: 0) {
            ContentUnavailableView {
                Label {
                    Text("placeholder.title", bundle: .module)
                } icon: {
                    Image(systemName: AppTab.settings.systemImage)
                }
            } description: {
                Text("settings.placeholder", bundle: .module)
            }
            .accessibilityIdentifier("settingsScreen")
            #if DEBUG
                if let sampleData = dependencies.sampleData {
                    DeveloperSection(sampleData: sampleData, restTimer: dependencies.restTimer)
                }
            #endif
        }
        .screenBackground()
        .navigationTitle(AppTab.settings.title)
    }
}

#if DEBUG
    /// Yalnızca debug: örnek veri üretme ve tüm verileri silme (spec §8). İkisi de veri sildiği için onay ister;
    /// sonuç toast ile bildirilir. Devam eden antrenman da silindiği için dinlenme sayacı durdurulur.
    private struct DeveloperSection: View {
        let sampleData: any SampleDataControlling
        let restTimer: RestTimer

        @State private var isConfirmingGenerate = false
        @State private var isConfirmingDeleteAll = false
        @State private var isWorking = false
        @State private var message: String?
        @State private var messageId = 0

        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                Text("settings.debug.section", bundle: .module)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Button {
                    isConfirmingGenerate = true
                } label: {
                    Text("settings.debug.generate", bundle: .module)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("settings.generateSampleData")
                .confirmationDialog(
                    Text("settings.debug.generate.title", bundle: .module),
                    isPresented: $isConfirmingGenerate,
                    titleVisibility: .visible
                ) {
                    Button(role: .destructive) {
                        run(generate)
                    } label: {
                        Text("settings.debug.generate.confirm", bundle: .module)
                    }
                    .accessibilityIdentifier("settings.generateSampleData.confirm")
                } message: {
                    Text("settings.debug.generate.message", bundle: .module)
                }
                Button(role: .destructive) {
                    isConfirmingDeleteAll = true
                } label: {
                    Text("settings.debug.deleteAll", bundle: .module)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("settings.deleteAllData")
                .confirmationDialog(
                    Text("settings.debug.deleteAll.title", bundle: .module),
                    isPresented: $isConfirmingDeleteAll,
                    titleVisibility: .visible
                ) {
                    Button(role: .destructive) {
                        run(deleteAll)
                    } label: {
                        Text("settings.debug.deleteAll.confirm", bundle: .module)
                    }
                    .accessibilityIdentifier("settings.deleteAllData.confirm")
                } message: {
                    Text("settings.debug.deleteAll.message", bundle: .module)
                }
            }
            .disabled(isWorking)
            .padding(16)
            .toast(message, id: message == nil ? nil : messageId) { id in
                if id == messageId { message = nil }
            }
        }

        private func generate() async throws -> String {
            let written = try await sampleData.generate(calendar: .current)
            return String(
                localized: "settings.debug.generated \(written.workouts) \(written.routines)", bundle: .module)
        }

        private func deleteAll() async throws -> String {
            try await sampleData.deleteAll()
            return localized("settings.debug.deleted")
        }

        private func run(_ action: @escaping @MainActor () async throws -> String) {
            isWorking = true
            Task {
                let text: String
                do {
                    text = try await action()
                    restTimer.skip()
                } catch {
                    text = localized("error.generic")
                }
                isWorking = false
                messageId += 1
                message = text
            }
        }
    }

    /// Preview'da "Geliştirici" bölümü görünsün diye veri yazmayan örnek.
    private struct PreviewSampleData: SampleDataControlling {
        func generate(calendar: Calendar) async throws -> (workouts: Int, routines: Int) { (40, 3) }
        func deleteAll() async throws {}
    }

    @MainActor private var previewDependencies: AppDependencies {
        var dependencies = AppDependencies.preview
        dependencies.sampleData = PreviewSampleData()
        return dependencies
    }

    #Preview("Light") {
        NavigationStack { SettingsScreen(dependencies: previewDependencies) }
    }

    #Preview("Dark") {
        NavigationStack { SettingsScreen(dependencies: previewDependencies) }
            .preferredColorScheme(.dark)
    }
#endif
