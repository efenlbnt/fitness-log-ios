import Domain
import SwiftUI

/// Ayarlar sekmesi (route): ViewModel'i kurar, sağlık anahtarını izler, izin durumunu ekran her göründüğünde ve
/// uygulama her öne geldiğinde yeniletir. Debug derlemesinde altta "Geliştirici" bölümü de görünür.
struct SettingsScreen: View {
    /// Kompozisyon kökü sağlık bağımlılıklarını vermediyse `nil`: sağlık bölümü gösterilmez.
    @State private var viewModel: SettingsViewModel?
    private let dependencies: AppDependencies
    #if DEBUG
        @State private var developerMessage: String?
        @State private var developerMessageId = 0
    #endif

    @Environment(\.scenePhase) private var scenePhase

    init(dependencies: AppDependencies) {
        if let gateway = dependencies.healthGateway, let healthSync = dependencies.healthSync {
            _viewModel = State(initialValue: SettingsViewModel(gateway: gateway, healthSync: healthSync))
        }
        self.dependencies = dependencies
    }

    var body: some View {
        SettingsContent(state: viewModel?.uiState ?? SettingsUiState()) {
            viewModel?.onEvent($0)
        } developer: {
            #if DEBUG
                if let sampleData = dependencies.sampleData {
                    DeveloperSection(sampleData: sampleData, restTimer: dependencies.restTimer) { text in
                        developerMessageId += 1
                        developerMessage = text
                    }
                }
            #endif
        }
        .task { await viewModel?.observeSyncEnabled() }
        .onAppear { viewModel?.onEvent(.screenActive) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { viewModel?.onEvent(.screenActive) }
        }
        #if DEBUG
            .toast(developerMessage, id: developerMessage == nil ? nil : developerMessageId) { id in
                if id == developerMessageId { developerMessage = nil }
            }
        #endif
    }
}

/// Ayarlar'ın stateless içeriği: sistem ayarları gibi gruplu liste; `developer` en altta.
struct SettingsContent<Developer: View>: View {
    let state: SettingsUiState
    let onEvent: (SettingsUiEvent) -> Void
    let developer: Developer

    init(
        state: SettingsUiState,
        onEvent: @escaping (SettingsUiEvent) -> Void,
        @ViewBuilder developer: () -> Developer = { EmptyView() }
    ) {
        self.state = state
        self.onEvent = onEvent
        self.developer = developer()
    }

    var body: some View {
        List {
            if let health = state.health {
                HealthSection(state: health, onEvent: onEvent)
            }
            developer
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle(AppTab.settings.title)
        // Toast'tan önce: dıştaki tanımlayıcı toast'un "toastMessage" tanımlayıcısını ezmesin.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settingsScreen")
        .toast(state.message.map { localized($0.kind.titleKey) }, id: state.message?.id) {
            onEvent(.messageDismissed(id: $0))
        }
    }
}

extension SettingsMessage.Kind {
    fileprivate var titleKey: String {
        switch self {
        case .genericError: "error.generic"
        }
    }
}

#if DEBUG
    /// Yalnızca debug: örnek veri üretme ve tüm verileri silme (spec §8). İkisi de veri sildiği için onay ister;
    /// sonuç `onResult` ile (route'un toast'u) bildirilir. Devam eden antrenman da silindiği için dinlenme sayacı
    /// durdurulur.
    private struct DeveloperSection: View {
        let sampleData: any SampleDataControlling
        let restTimer: RestTimer
        /// Yerelleştirilmiş sonuç metni.
        let onResult: (String) -> Void

        @State private var isConfirmingGenerate = false
        @State private var isConfirmingDeleteAll = false
        @State private var isWorking = false

        var body: some View {
            SettingsSection(title: "settings.debug.section", accessibilityIdentifier: "settings.debug.section") {
                Button {
                    isConfirmingGenerate = true
                } label: {
                    Text("settings.debug.generate", bundle: .module)
                        .frame(minHeight: 44)
                }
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
                        .frame(minHeight: 44)
                }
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
                onResult(text)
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

    /// Sağlık bölümünün bir durumu; `nil` = cihaz desteklemiyor (bölüm gizli).
    @MainActor private func healthPreview(_ health: HealthSectionUi?) -> some View {
        NavigationStack { SettingsContent(state: SettingsUiState(health: health)) { _ in } }
    }

    #Preview("Developer · Light") {
        NavigationStack { SettingsScreen(dependencies: previewDependencies) }
    }

    #Preview("Developer · Dark") {
        NavigationStack { SettingsScreen(dependencies: previewDependencies) }
            .preferredColorScheme(.dark)
    }

    #Preview("Sync off · Light") {
        healthPreview(HealthSectionUi(isSyncEnabled: false))
    }

    #Preview("Sync off · Dark") {
        healthPreview(HealthSectionUi(isSyncEnabled: false))
            .preferredColorScheme(.dark)
    }

    #Preview("Sync on · Light") {
        healthPreview(HealthSectionUi(isSyncEnabled: true))
    }

    #Preview("Sync on · Dark") {
        healthPreview(HealthSectionUi(isSyncEnabled: true))
            .preferredColorScheme(.dark)
    }

    #Preview("Permission not asked · Light") {
        healthPreview(HealthSectionUi(isSyncEnabled: true, permissionCard: .request))
    }

    #Preview("Permission not asked · Dark") {
        healthPreview(HealthSectionUi(isSyncEnabled: true, permissionCard: .request))
            .preferredColorScheme(.dark)
    }

    #Preview("Permission denied · Light") {
        healthPreview(HealthSectionUi(isSyncEnabled: true, permissionCard: .openSettings))
    }

    #Preview("Permission denied · Dark") {
        healthPreview(HealthSectionUi(isSyncEnabled: true, permissionCard: .openSettings))
            .preferredColorScheme(.dark)
    }

    #Preview("Health unsupported · Light") {
        healthPreview(nil)
    }

    #Preview("Health unsupported · Dark") {
        healthPreview(nil)
            .preferredColorScheme(.dark)
    }
#endif
