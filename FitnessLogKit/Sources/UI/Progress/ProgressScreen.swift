import Domain
import SwiftUI

/// İlerleme sekmesi (route): ViewModel'i kurar, bitmiş antrenmanları ve seri hedefi ayarını izler.
struct ProgressScreen: View {
    @State private var viewModel: ProgressViewModel

    init(dependencies: AppDependencies) {
        _viewModel = State(
            initialValue: ProgressViewModel(
                repository: dependencies.workoutRepository,
                clock: dependencies.clock,
                settingsRepository: dependencies.settingsRepository
            )
        )
    }

    var body: some View {
        ProgressContent(state: viewModel.uiState, onEvent: viewModel.onEvent)
            .task { await viewModel.observeWorkouts() }
            .task { await viewModel.observeSettings() }
    }
}

/// İlerleme'nin stateless içeriği: özet, haftalık hacim, 1RM grafiği ve rekorlar; ya da yükleme, hata, boş durum.
struct ProgressContent: View {
    let state: ProgressUiState
    let onEvent: (ProgressUiEvent) -> Void

    var body: some View {
        content
            .screenBackground()
            .navigationTitle(AppTab.progress.title)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("progressScreen")
    }

    @ViewBuilder
    private var content: some View {
        switch state.content {
        case .loading:
            ProgressView()
        case .loadFailed:
            ContentUnavailableView {
                Label {
                    Text("error.generic", bundle: .module)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            }
        case .empty:
            ContentUnavailableView {
                Label {
                    Text("progress.empty.title", bundle: .module)
                } icon: {
                    Image(systemName: AppTab.progress.systemImage)
                }
            } description: {
                Text("progress.empty.description", bundle: .module)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("progress.emptyState")
        case .loaded(let overview):
            List {
                Section {
                    ProgressSummary(thisWeek: overview.thisWeek, streak: overview.streak)
                }
                Section {
                    WeeklyVolumeChart(weeks: overview.weeklyVolumes)
                } header: {
                    Text("progress.volumeChart.title", bundle: .module)
                }
                OneRepMaxSection(overview: overview, onEvent: onEvent)
                if let records = overview.records {
                    Section {
                        ForEach(RecordType.allCases, id: \.self) { RecordRow(type: $0, record: records[$0]) }
                    } header: {
                        Text("progress.records.title", bundle: .module)
                            .accessibilityIdentifier("progress.records")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .readableContentWidth()
        }
    }
}

/// "82.5 kg" / "182 lb" gibi ağırlık metni; sayı `unit` biriminde, `DisplayNumberFormat`'tan biçimli gelir.
func progressWeightText(_ formatted: String, unit: WeightUnit) -> Text {
    Text("progress.weight \(formatted) \(unit.symbol)", bundle: .module)
}

#if DEBUG
    #Preview("Progress · Light") {
        NavigationStack { ProgressScreen(dependencies: .preview(workoutRepository: .progressSample)) }
    }

    #Preview("Progress · Dark") {
        NavigationStack { ProgressScreen(dependencies: .preview(workoutRepository: .progressSample)) }
            .preferredColorScheme(.dark)
    }

    #Preview("Progress · iPad", traits: .fixedLayout(width: 1180, height: 820)) {
        NavigationStack { ProgressScreen(dependencies: .preview(workoutRepository: .progressSample)) }
    }

    #Preview("Progress · Landscape · Dark", traits: .fixedLayout(width: 874, height: 402)) {
        NavigationStack { ProgressScreen(dependencies: .preview(workoutRepository: .progressSample)) }
            .preferredColorScheme(.dark)
    }

    #Preview("Progress · Empty") {
        NavigationStack { ProgressScreen(dependencies: .preview) }
    }

    #Preview("Progress · Empty · Dark") {
        NavigationStack { ProgressScreen(dependencies: .preview) }
            .preferredColorScheme(.dark)
    }
#endif
