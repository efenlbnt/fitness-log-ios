import Domain
import SwiftUI

/// Ayarlar sekmesi (route): ViewModel'i kurar, ayarları ve sağlık anahtarını izler, izin durumlarını ekran her
/// göründüğünde ve uygulama her öne geldiğinde yeniletir. Debug derlemesinde altta "Geliştirici" bölümü de görünür.
struct SettingsScreen: View {
    /// Kompozisyon kökü ayar ve sağlık bağımlılıklarını vermediyse (preview) `nil`: yalnız "Geliştirici" görünür.
    @State private var viewModel: SettingsViewModel?
    private let dependencies: AppDependencies
    #if DEBUG
        @State private var developerMessage: String?
        @State private var developerMessageId = 0
    #endif

    @Environment(\.scenePhase) private var scenePhase

    init(dependencies: AppDependencies) {
        if let gateway = dependencies.healthGateway, let healthSync = dependencies.healthSync,
            let settingsRepository = dependencies.settingsRepository,
            let reminderScheduler = dependencies.reminderScheduler
        {
            _viewModel = State(
                initialValue: SettingsViewModel(
                    gateway: gateway,
                    healthSync: healthSync,
                    settingsRepository: settingsRepository,
                    reminderScheduler: reminderScheduler,
                    workoutRepository: dependencies.workoutRepository,
                    clock: dependencies.clock
                )
            )
        }
        self.dependencies = dependencies
    }

    var body: some View {
        SettingsContent(state: viewModel?.uiState ?? SettingsUiState(), appVersion: Self.appVersion) {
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
        .task { await viewModel?.observeSettings() }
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

    /// "1.0 (1)": `CFBundleShortVersionString` (`CFBundleVersion`); okunamazsa boş.
    private static var appVersion: String {
        let info = Bundle.main.infoDictionary
        guard let version = info?["CFBundleShortVersionString"] as? String else { return "" }
        guard let build = info?["CFBundleVersion"] as? String else { return version }
        return "\(version) (\(build))"
    }
}

/// Ayarlar'ın stateless içeriği: sistem ayarları gibi gruplu liste (Birimler, Görünüm, Dil, Antrenman, Hatırlatıcı,
/// Sağlık, Veri, Hakkında); `developer` en altta. Hazırlanan CSV'yi kaydetme penceresi de buradan açılır.
struct SettingsContent<Developer: View>: View {
    let state: SettingsUiState
    let appVersion: String
    let onEvent: (SettingsUiEvent) -> Void
    let developer: Developer

    @Environment(\.openURL) private var openURL

    init(
        state: SettingsUiState,
        appVersion: String = "",
        onEvent: @escaping (SettingsUiEvent) -> Void,
        @ViewBuilder developer: () -> Developer = { EmptyView() }
    ) {
        self.state = state
        self.appVersion = appVersion
        self.onEvent = onEvent
        self.developer = developer()
    }

    var body: some View {
        List {
            if let settings = state.settings {
                UnitsSection(unit: settings.weightUnit, onEvent: onEvent)
                AppearanceSection(theme: settings.theme, onEvent: onEvent)
                LanguageSection()
                WorkoutPreferencesSection(
                    defaultRestSec: settings.defaultRestSec,
                    weeklyStreakTargetDays: settings.weeklyStreakTargetDays,
                    onEvent: onEvent
                )
                ReminderSection(reminder: settings.reminder, onEvent: onEvent)
            }
            if let health = state.health {
                HealthSection(state: health, onEvent: onEvent)
            }
            if state.settings != nil {
                DataSection(isExporting: state.isExporting, onEvent: onEvent)
                AboutSection(appVersion: appVersion)
            }
            developer
        }
        .scrollContentBackground(.hidden)
        .readableContentWidth()
        .screenBackground()
        .navigationTitle(AppTab.settings.title)
        // Toast'tan önce: dıştaki tanımlayıcı toast'un "toastMessage" tanımlayıcısını ezmesin.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settingsScreen")
        .toast(
            state.message.map(\.kind.text),
            id: state.message?.id,
            // Eylemli mesaj zamanla kapanmaz (WCAG zaman sınırı); kapatma düğmesi veya kaydırma ile kapanır.
            duration: state.message?.kind == .notificationPermissionDenied ? nil : .seconds(3),
            action: openSettingsAction
        ) {
            onEvent(.messageDismissed(id: $0))
        }
        .fileExporter(
            // Pencere kapanınca sonuç `onCompletion` / `onCancellation` ile gelir.
            isPresented: Binding(get: { state.pendingExport != nil }, set: { _ in }),
            document: state.pendingExport.map { CsvDocument(data: $0.data) },
            contentTypes: [.commaSeparatedText],
            defaultFilename: state.pendingExport?.fileName
        ) { result in
            switch result {
            case .success: onEvent(.exportSaved)
            case .failure(let error): onEvent(.exportFailed(String(describing: error)))
            }
        } onCancellation: {
            onEvent(.exportCancelled)
        }
    }
}

extension SettingsContent {
    /// "Bildirimlere izin ver" mesajındaki "Ayarlar" eylemi; basınca mesaj kapanır, sistem Ayarları açılır.
    fileprivate var openSettingsAction: ToastAction? {
        guard let message = state.message, message.kind == .notificationPermissionDenied, let appSettingsURL else {
            return nil
        }
        return ToastAction(
            label: localized("settings.reminder.permission.openSettings"),
            accessibilityIdentifier: "settings.reminder.openSettings"
        ) {
            onEvent(.messageDismissed(id: message.id))
            openURL(appSettingsURL)
        }
    }
}

extension SettingsMessage.Kind {
    /// Toast metni.
    fileprivate var text: String {
        switch self {
        case .genericError: localized("error.generic")
        case .exported(let workoutCount) where workoutCount == 0: localized("settings.export.empty")
        case .exported(let workoutCount): String(localized: "settings.export.done \(workoutCount)", bundle: .module)
        case .notificationPermissionDenied: localized("settings.reminder.permission.denied")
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

    /// Bütün bölümler; hatırlatıcı açık, lb ve koyu tema seçili, bildirim izni reddedildi mesajı açık.
    @MainActor private var allSectionsPreview: some View {
        let settings = UserSettings(
            weightUnit: .lb, theme: .dark, defaultRestSec: 120, weeklyStreakTargetDays: 3,
            reminder: ReminderSettings(isEnabled: true, days: [.monday, .wednesday, .friday]))
        let state = SettingsUiState(
            settings: settings, health: HealthSectionUi(isSyncEnabled: true),
            message: SettingsMessage(kind: .notificationPermissionDenied, id: 1))
        return NavigationStack { SettingsContent(state: state, appVersion: "1.0 (1)") { _ in } }
    }

    #Preview("All sections · Light") {
        allSectionsPreview
    }

    #Preview("All sections · Dark") {
        allSectionsPreview
            .preferredColorScheme(.dark)
    }

    #Preview("All sections · iPad", traits: .fixedLayout(width: 1180, height: 820)) {
        allSectionsPreview
    }

    #Preview("All sections · Landscape · Dark", traits: .fixedLayout(width: 874, height: 402)) {
        allSectionsPreview
            .preferredColorScheme(.dark)
    }

    #Preview("Reminder off · Light") {
        NavigationStack { SettingsContent(state: SettingsUiState(settings: UserSettings())) { _ in } }
    }

    #Preview("Reminder off · Dark") {
        NavigationStack { SettingsContent(state: SettingsUiState(settings: UserSettings())) { _ in } }
            .preferredColorScheme(.dark)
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
