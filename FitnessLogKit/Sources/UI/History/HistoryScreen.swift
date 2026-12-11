import Domain
import SwiftUI

/// Geçmiş sekmesi (route): ViewModel'i kurar, gösterilen ayı izler, detaya geçişi ve detaydan gelen silme isteğini
/// bağlar. Geri alma yalnız ekran görünürken geçerlidir: ekran kaybolunca veya uygulama etkin olmayınca silme
/// kalıcı olur (spec §7).
struct HistoryScreen: View {
    @State private var viewModel: HistoryViewModel
    private let dependencies: AppDependencies

    @Environment(\.scenePhase) private var scenePhase

    init(dependencies: AppDependencies) {
        _viewModel = State(
            initialValue: HistoryViewModel(repository: dependencies.workoutRepository, clock: dependencies.clock))
        self.dependencies = dependencies
    }

    var body: some View {
        let state = viewModel.uiState
        HistoryContent(state: state, onEvent: viewModel.onEvent)
            .navigationDestination(for: WorkoutDetailRoute.self) { route in
                WorkoutDetailScreen(route: route, dependencies: dependencies) {
                    viewModel.onEvent(.deleteRequested(workoutId: route.workoutId))
                }
            }
            .task(id: state.month) { await viewModel.observeWorkouts() }
            .onDisappear { viewModel.onEvent(.screenHidden) }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { viewModel.onEvent(.screenHidden) }
            }
    }
}

/// Geçmiş'in stateless içeriği: takvim, gün süzgeci başlığı, antrenman listesi veya boş durum, "Geri al" toast'u.
struct HistoryContent: View {
    let state: HistoryUiState
    let onEvent: (HistoryUiEvent) -> Void

    var body: some View {
        List {
            Section {
                MonthCalendarView(state: state, onEvent: onEvent)
            }
            if let day = state.selectedDay {
                dayFilterHeader(day)
            }
            workoutsSection
        }
        .scrollContentBackground(.hidden)
        .readableContentWidth()
        .animatesListChanges(state.workouts?.map(\.id))
        .screenBackground()
        .navigationTitle(AppTab.history.title)
        // Toast'tan önce: dıştaki tanımlayıcı toast'un "toastMessage" tanımlayıcısını ezmesin.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("historyScreen")
        .toast(
            state.message.map { localized($0.kind.titleKey) },
            id: state.message?.id,
            // Eylemli mesaj zamanla kapanmaz (Adım 05 kararı); X, kaydırma veya ekrandan ayrılınca kapanır.
            duration: state.message?.kind == .workoutDeleted ? nil : .seconds(3),
            action: undoAction
        ) {
            onEvent(.messageDismissed(id: $0))
        }
    }

    private var undoAction: ToastAction? {
        guard let message = state.message, message.kind == .workoutDeleted else { return nil }
        return ToastAction(label: localized("history.undo"), accessibilityIdentifier: "undoDelete") {
            onEvent(.undoTapped(messageId: message.id))
        }
    }

    private func dayFilterHeader(_ day: Date) -> some View {
        HStack(spacing: 8) {
            Text(day, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                onEvent(.dayFilterCleared)
            } label: {
                Text("history.showWholeMonth", bundle: .module)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.borderless)
            .tint(Palette.accent)
            .accessibilityIdentifier("history.showWholeMonth")
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
    }

    @ViewBuilder
    private var workoutsSection: some View {
        if let workouts = state.workouts {
            if workouts.isEmpty {
                ContentUnavailableView {
                    Label {
                        state.selectedDay == nil
                            ? Text("history.empty.month", bundle: .module) : Text("history.empty.day", bundle: .module)
                    } icon: {
                        Image(systemName: AppTab.history.systemImage)
                    }
                } description: {
                    Text("history.empty.description", bundle: .module)
                }
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(workouts) { workout in
                        NavigationLink(value: WorkoutDetailRoute(workoutId: workout.id)) {
                            HistoryRow(workout: workout)
                        }
                        .accessibilityIdentifier("historyRow")
                    }
                }
            }
        } else if state.loadFailed {
            ContentUnavailableView {
                Label {
                    Text("error.generic", bundle: .module)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            }
            .listRowBackground(Color.clear)
        } else {
            ProgressView()
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
        }
    }
}

/// Listedeki antrenman: ad (yoksa varsayılan başlık), tarih/saat, süre · egzersiz sayısı · hacim (0 ise yok).
private struct HistoryRow: View {
    let workout: HistoryRowUi

    @Environment(\.locale) private var locale
    @Environment(\.weightUnit) private var weightUnit

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HistoryFormat.title(workout.name)
                .font(.headline)
                .lineLimit(1)
            Text(workout.startedAt, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute())
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(verbatim: stats)
                .font(.subheadline)
        }
        .padding(.vertical, 4)
    }

    private var stats: String {
        var parts: [String] = []
        if let duration = workout.duration { parts.append(HistoryFormat.duration(duration, locale: locale)) }
        parts.append(String(localized: "history.exerciseCount \(workout.exerciseCount)", bundle: .module))
        if workout.volumeKg > 0 {
            parts.append(HistoryFormat.volume(workout.volumeKg, unit: weightUnit, locale: locale))
        }
        return parts.joined(separator: " · ")
    }
}

extension HistoryMessage.Kind {
    /// String Catalog anahtarı.
    fileprivate var titleKey: String {
        switch self {
        case .workoutDeleted: "history.message.deleted"
        case .restoreFailed: "history.message.restoreFailed"
        case .genericError: "error.generic"
        }
    }
}

#if DEBUG
    #Preview("History · Light") {
        NavigationStack { HistoryScreen(dependencies: .preview(workoutRepository: .sample)) }
    }

    #Preview("History · Dark") {
        NavigationStack { HistoryScreen(dependencies: .preview(workoutRepository: .sample)) }
            .preferredColorScheme(.dark)
    }

    #Preview("History · iPad", traits: .fixedLayout(width: 1180, height: 820)) {
        NavigationStack { HistoryScreen(dependencies: .preview(workoutRepository: .sample)) }
    }

    #Preview("History · Landscape · Dark", traits: .fixedLayout(width: 874, height: 402)) {
        NavigationStack { HistoryScreen(dependencies: .preview(workoutRepository: .sample)) }
            .preferredColorScheme(.dark)
    }

    #Preview("History · Empty") {
        NavigationStack { HistoryScreen(dependencies: .preview) }
    }

    #Preview("History · Empty · Dark") {
        NavigationStack { HistoryScreen(dependencies: .preview) }
            .preferredColorScheme(.dark)
    }
#endif
