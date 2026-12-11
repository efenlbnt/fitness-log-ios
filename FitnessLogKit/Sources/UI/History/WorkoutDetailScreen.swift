import Domain
import SwiftUI

/// Antrenman detayı (route): ViewModel'i kurar, antrenmanı izler, "Rutin olarak kaydet" sheet'ini açar. Silme
/// onaylanınca `onDelete` çağrılır (silmeyi Geçmiş yapar) ve ekran kapanır.
struct WorkoutDetailScreen: View {
    @State private var viewModel: WorkoutDetailViewModel
    private let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.weightUnit) private var weightUnit

    init(route: WorkoutDetailRoute, dependencies: AppDependencies, onDelete: @escaping () -> Void) {
        _viewModel = State(
            initialValue: WorkoutDetailViewModel(
                workoutId: route.workoutId,
                workoutRepository: dependencies.workoutRepository,
                routineRepository: dependencies.routineRepository
            )
        )
        self.onDelete = onDelete
    }

    var body: some View {
        let state = viewModel.uiState
        WorkoutDetailContent(
            state: state,
            name: viewModel.name,
            note: viewModel.note,
            inputs: viewModel.inputs,
            onEvent: viewModel.onEvent
        )
        .routineNameSheet(
            isPresented: state.saveAsRoutine != nil,
            name: $viewModel.routineName,
            error: state.saveAsRoutine?.nameError,
            onSave: { viewModel.onEvent(.saveAsRoutineConfirmed) },
            onCancel: { viewModel.onEvent(.saveAsRoutineDismissed) }
        )
        .onChange(of: state.isDeletionRequested) { _, requested in
            guard requested else { return }
            onDelete()
            dismiss()
        }
        .onChange(of: weightUnit, initial: true) { _, unit in viewModel.onEvent(.weightUnitChanged(unit)) }
        .task { await viewModel.observeWorkout() }
    }
}

/// Detayın stateless içeriği: görüntüleme (özet, not, egzersizler ve setler; menüde Düzenle / Rutin olarak kaydet /
/// Sil) veya düzenleme modu (`WorkoutEditList`; İptal / Kaydet), onaylar ve mesajlar.
struct WorkoutDetailContent: View {
    let state: WorkoutDetailUiState
    let name: String
    let note: String
    let inputs: [Int64: SetInputText]
    let onEvent: (WorkoutDetailUiEvent) -> Void

    var body: some View {
        content
            .screenBackground()
            .navigationTitle(title)
            .navigationBarTitleDisplayModeInline()
            // Düzenlerken sistem geri düğmesi (ve kaydırarak geri) yok: çıkış İptal'den, onaylı.
            .navigationBarBackButtonHidden(state.edit != nil)
            .toolbar { toolbar }
            .alert(
                state.dialog?.title ?? Text(verbatim: ""),
                isPresented: Binding(get: { state.dialog != nil }, set: { if !$0 { onEvent(.dialogDismissed) } }),
                presenting: state.dialog,
                actions: dialogActions,
                message: { $0.message }
            )
            // Toast'tan önce: dıştaki tanımlayıcı toast'un "toastMessage" tanımlayıcısını ezmesin.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("workoutDetail")
            .toast(state.message.map { localized($0.kind.titleKey) }, id: state.message?.id) {
                onEvent(.messageDismissed(id: $0))
            }
    }

    private var title: Text {
        if state.edit != nil { return Text("workoutDetail.edit.title", bundle: .module) }
        if case .loaded(let workout) = state.content { return HistoryFormat.title(workout.name) }
        return Text(verbatim: "")
    }

    @ViewBuilder
    private var content: some View {
        switch state.content {
        case .loading:
            ProgressView()
        case .notFound:
            ContentUnavailableView {
                Label {
                    Text("workoutDetail.notFound.title", bundle: .module)
                } icon: {
                    Image(systemName: "questionmark.folder")
                }
            } description: {
                Text("workoutDetail.notFound.description", bundle: .module)
            }
        case .loadFailed:
            ContentUnavailableView {
                Label {
                    Text("error.generic", bundle: .module)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            }
        case .loaded(let workout):
            if let edit = state.edit {
                WorkoutEditList(edit: edit, name: name, note: note, inputs: inputs, onEvent: onEvent)
            } else {
                WorkoutDetailList(workout: workout)
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if let edit = state.edit {
            ToolbarItem(placement: .cancellationAction) {
                Button {
                    onEvent(.cancelTapped)
                } label: {
                    Text("workoutDetail.edit.cancel", bundle: .module)
                }
                .disabled(edit.isSaving)
                .accessibilityIdentifier("workoutEdit.cancel")
            }
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    onEvent(.saveTapped)
                } label: {
                    Text("workoutDetail.edit.save", bundle: .module)
                }
                .disabled(edit.isSaving)
                .accessibilityIdentifier("workoutEdit.save")
            }
        } else if case .loaded = state.content {
            ToolbarItem(placement: .primaryAction) {
                menu
            }
        }
    }

    private var menu: some View {
        Menu {
            Button {
                onEvent(.editTapped)
            } label: {
                Label {
                    Text("workoutDetail.edit", bundle: .module)
                } icon: {
                    Image(systemName: "pencil")
                }
            }
            .accessibilityIdentifier("workoutDetail.edit")
            Button {
                onEvent(.saveAsRoutineTapped)
            } label: {
                Label {
                    Text("workout.saveAsRoutine", bundle: .module)
                } icon: {
                    Image(systemName: "list.bullet.rectangle")
                }
            }
            .accessibilityIdentifier("workoutDetail.saveAsRoutine")
            Button(role: .destructive) {
                onEvent(.deleteTapped)
            } label: {
                Label {
                    Text("workoutDetail.delete", bundle: .module)
                } icon: {
                    Image(systemName: "trash")
                }
            }
            .accessibilityIdentifier("workoutDetail.delete")
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel(Text("workoutDetail.menu", bundle: .module))
        .accessibilityIdentifier("workoutDetail.menu")
    }

    @ViewBuilder
    private func dialogActions(_ dialog: WorkoutDetailDialog) -> some View {
        switch dialog {
        case .noSets:
            Button(role: .destructive) {
                onEvent(.deleteConfirmed)
            } label: {
                Text("workoutDetail.delete", bundle: .module)
            }
            .accessibilityIdentifier("workoutDetail.deleteConfirm")
            Button(role: .cancel) {
                onEvent(.dialogDismissed)
            } label: {
                Text("workoutDetail.discard.keep", bundle: .module)
            }
        case .discardChanges:
            Button(role: .destructive) {
                onEvent(.discardConfirmed)
            } label: {
                Text("workoutDetail.discard.confirm", bundle: .module)
            }
            .accessibilityIdentifier("workoutEdit.discardConfirm")
            Button(role: .cancel) {
                onEvent(.dialogDismissed)
            } label: {
                Text("workoutDetail.discard.keep", bundle: .module)
            }
        }
    }
}

/// Görüntüleme: tarih ve saatler, süre ve hacim, not, egzersiz başına setler.
private struct WorkoutDetailList: View {
    let workout: WorkoutDetailUi

    @Environment(\.locale) private var locale
    @Environment(\.weightUnit) private var weightUnit

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(workout.startedAt, format: .dateTime.weekday(.wide).day().month(.wide).year())
                        .font(.headline)
                    Text(verbatim: timeRange)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                if let duration = workout.duration {
                    LabeledContent {
                        Text(verbatim: HistoryFormat.duration(duration, locale: locale))
                    } label: {
                        Text("workoutDetail.duration", bundle: .module)
                    }
                }
                LabeledContent {
                    Text(
                        verbatim: workout.volumeKg > 0
                            ? HistoryFormat.volume(workout.volumeKg, unit: weightUnit, locale: locale) : "—")
                } label: {
                    Text("workoutDetail.volume", bundle: .module)
                }
                .accessibilityIdentifier("workoutDetail.volume")
            }
            if let note = workout.note {
                Section {
                    Text(verbatim: note)
                } header: {
                    Text("workoutDetail.note", bundle: .module)
                }
            }
            ForEach(workout.exercises) { exercise in
                Section {
                    ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                        LabeledContent {
                            setValuesText(set, type: exercise.type, unit: weightUnit, locale: locale)
                                .monospacedDigit()
                        } label: {
                            Text("workoutDetail.set \(index + 1)", bundle: .module)
                        }
                    }
                } header: {
                    Text(verbatim: exercise.name)
                        .font(.headline)
                        .foregroundStyle(Palette.accent)
                        .textCase(nil)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .readableContentWidth()
    }

    /// "18:05–19:17"; bitiş yoksa yalnız başlangıç.
    private var timeRange: String {
        let style = Date.FormatStyle(date: .omitted, time: .shortened).locale(locale)
        let start = workout.startedAt.formatted(style)
        guard let finishedAt = workout.finishedAt else { return start }
        return "\(start)–\(finishedAt.formatted(style))"
    }
}

extension WorkoutDetailDialog {
    fileprivate var title: Text {
        switch self {
        case .discardChanges: Text("workoutDetail.discard.title", bundle: .module)
        case .noSets: Text("workoutDetail.noSets.title", bundle: .module)
        }
    }

    fileprivate var message: Text {
        switch self {
        case .discardChanges: Text("workoutDetail.discard.message", bundle: .module)
        case .noSets: Text("workoutDetail.noSets.message", bundle: .module)
        }
    }
}

extension WorkoutDetailMessage.Kind {
    /// String Catalog anahtarı.
    fileprivate var titleKey: String {
        switch self {
        case .routineSaved: "workout.message.routineSaved"
        case .missingValues: "workoutDetail.missingValues"
        case .genericError: "error.generic"
        }
    }
}

#if DEBUG
    @MainActor private var previewDependencies: AppDependencies { .preview(workoutRepository: .sample) }

    #Preview("Detail · Light") {
        NavigationStack {
            WorkoutDetailScreen(route: WorkoutDetailRoute(workoutId: 3), dependencies: previewDependencies) {}
        }
    }

    #Preview("Detail · Dark") {
        NavigationStack {
            WorkoutDetailScreen(route: WorkoutDetailRoute(workoutId: 2), dependencies: previewDependencies) {}
        }
        .preferredColorScheme(.dark)
    }

    #Preview("Detail · Not found") {
        NavigationStack {
            WorkoutDetailScreen(route: WorkoutDetailRoute(workoutId: 99), dependencies: previewDependencies) {}
        }
    }
#endif
