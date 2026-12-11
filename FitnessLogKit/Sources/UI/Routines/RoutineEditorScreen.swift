import Domain
import SwiftUI

/// Rutin editörü (route): ViewModel'i kurar, düzenlenecek rutini okur, egzersiz seçiciyi açar ve iş bitince geri
/// döner.
struct RoutineEditorScreen: View {
    @State private var viewModel: RoutineEditorViewModel
    private let exerciseRepository: any ExerciseRepository

    @Environment(\.dismiss) private var dismiss

    init(route: RoutineEditorRoute, dependencies: AppDependencies) {
        _viewModel = State(
            initialValue: RoutineEditorViewModel(
                routineId: route.routineId,
                routineRepository: dependencies.routineRepository,
                exerciseRepository: dependencies.exerciseRepository
            )
        )
        exerciseRepository = dependencies.exerciseRepository
    }

    var body: some View {
        let state = viewModel.uiState
        RoutineEditorContent(state: state, name: $viewModel.name, onEvent: viewModel.onEvent)
            .sheet(
                isPresented: Binding(
                    get: { state.isPickerPresented },
                    set: { if !$0 { viewModel.onEvent(.pickerDismissed) } }
                )
            ) {
                ExercisePickerSheet(repository: exerciseRepository) {
                    viewModel.onEvent(.exercisesPicked($0))
                }
            }
            .onChange(of: state.isClosed) { _, isClosed in
                if isClosed { dismiss() }
            }
            .task { await viewModel.load() }
    }
}

/// Rutin editörünün stateless içeriği: ad, sıralanabilir egzersiz satırları (hedef set, tekrar, dinlenme),
/// kaydet ve kaydedilmemiş değişiklik onayı. Sistem geri düğmesi gizlidir; "Kapat" onayı ViewModel'e sorar.
struct RoutineEditorContent: View {
    let state: RoutineEditorUiState
    @Binding var name: String
    let onEvent: (RoutineEditorUiEvent) -> Void

    var body: some View {
        content
            .screenBackground()
            .navigationTitle(
                state.isNew
                    ? Text("routineEditor.title.new", bundle: .module)
                    : Text("routineEditor.title.edit", bundle: .module)
            )
            .navigationBarTitleDisplayModeInline()
            .navigationBarBackButtonHidden()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        onEvent(.backTapped)
                    } label: {
                        Text("routineEditor.close", bundle: .module)
                    }
                    .disabled(state.isSaving || state.isAddingExercises)
                    .accessibilityIdentifier("routineEditor.close")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        onEvent(.saveTapped)
                    } label: {
                        Text("routineEditor.save", bundle: .module)
                    }
                    .disabled(
                        state.isLoading || state.isMissing || state.loadFailed || state.isSaving
                            || state.isAddingExercises
                    )
                    .accessibilityIdentifier("routineEditor.save")
                }
            }
            .alert(
                Text("routineEditor.discard.title", bundle: .module),
                isPresented: Binding(
                    get: { state.isDiscardDialogPresented },
                    set: { if !$0 { onEvent(.discardCancelled) } }
                )
            ) {
                Button(role: .destructive) {
                    onEvent(.discardConfirmed)
                } label: {
                    Text("routineEditor.discard.confirm", bundle: .module)
                }
                Button(role: .cancel) {
                    onEvent(.discardCancelled)
                } label: {
                    Text("routineEditor.discard.keep", bundle: .module)
                }
            } message: {
                Text("routineEditor.discard.message", bundle: .module)
            }
            // Toast'tan önce: dıştaki tanımlayıcı toast'un "toastMessage" tanımlayıcısını ezmesin.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("routineEditor")
            .toast(state.errorMessageId.map { _ in localized("error.generic") }, id: state.errorMessageId) {
                onEvent(.messageShown(id: $0))
            }
    }

    @ViewBuilder
    private var content: some View {
        if state.isLoading {
            ProgressView()
        } else if state.loadFailed {
            ContentUnavailableView {
                Label {
                    Text("error.generic", bundle: .module)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            }
        } else if state.isMissing {
            ContentUnavailableView {
                Label {
                    Text("routineEditor.missing.title", bundle: .module)
                } icon: {
                    Image(systemName: "questionmark.folder")
                }
            } description: {
                Text("routineEditor.missing.description", bundle: .module)
            }
        } else {
            List {
                RoutineNameSection(name: $name, error: state.nameError, identifier: "routineEditor.name")
                exercisesSection
            }
            .scrollContentBackground(.hidden)
            .readableContentWidth()
            .animatesListChanges(state.rows.map(\.id))
        }
    }

    private var exercisesSection: some View {
        Section {
            ForEach(Array(state.rows.enumerated()), id: \.element.id) { index, row in
                RoutineExerciseRowView(
                    row: row,
                    canMoveUp: index > 0,
                    canMoveDown: index < state.rows.count - 1,
                    onEvent: onEvent
                )
            }
            .onMove { onEvent(.rowsMoved(from: $0, destination: $1)) }
            .onDelete { indices in
                for index in indices { onEvent(.rowRemoved(rowId: state.rows[index].id)) }
            }
            Button {
                onEvent(.addExercisesTapped)
            } label: {
                Label {
                    Text("routineEditor.addExercise", bundle: .module)
                } icon: {
                    Image(systemName: "plus")
                }
                .frame(minHeight: 44)
            }
            .accessibilityIdentifier("routineEditor.addExercise")
        } header: {
            Text("routineEditor.exercises", bundle: .module)
        } footer: {
            if state.showsNoExercisesError {
                Text("routineEditor.noExercises", bundle: .module)
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("routineEditor.noExercisesError")
            }
        }
    }
}

/// Editördeki egzersiz satırı: ad (VoiceOver'da "Yukarı/Aşağı taşı" eylemleri), hedef set stepper'ı, hedef tekrar
/// (DURATION'da yok) ve dinlenme alanları. Boş alan "hedef yok" / "varsayılan dinlenme" demektir.
private struct RoutineExerciseRowView: View {
    let row: RoutineEditorRowUi
    let canMoveUp: Bool
    let canMoveDown: Bool
    let onEvent: (RoutineEditorUiEvent) -> Void

    /// Boş dinlenme alanının yer tutucusu: egzersize dinlenme yazılmazsa ayardaki varsayılan kullanılır.
    @Environment(\.defaultRestSec) private var defaultRestSec

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: row.name)
                .font(.headline)
                .accessibilityIdentifier("routineEditor.exerciseName")
            Stepper(
                value: Binding(
                    get: { row.targetSets },
                    set: { onEvent(.targetSetsChanged(rowId: row.id, targetSets: $0)) }
                ),
                in: RoutineLimits.targetSets
            ) {
                Text("routineEditor.sets \(row.targetSets)", bundle: .module)
                    .monospacedDigit()
            }
            .accessibilityIdentifier("routineEditor.targetSets")
            HStack(alignment: .top, spacing: 16) {
                if row.showsReps {
                    RoutineNumberField(
                        title: Text("routineEditor.reps", bundle: .module),
                        accessibilityLabel: Text("routineEditor.reps.a11y \(row.name)", bundle: .module),
                        text: row.reps,
                        placeholder: nil,
                        range: RoutineLimits.targetReps,
                        isValid: row.isRepsValid,
                        identifier: "routineEditor.reps"
                    ) { onEvent(.repsChanged(rowId: row.id, text: $0)) }
                }
                RoutineNumberField(
                    title: Text("routineEditor.rest", bundle: .module),
                    accessibilityLabel: Text("routineEditor.rest.a11y \(row.name)", bundle: .module),
                    text: row.rest,
                    placeholder: String(defaultRestSec),
                    range: RoutineLimits.restSec,
                    isValid: row.isRestValid,
                    identifier: "routineEditor.rest"
                ) { onEvent(.restChanged(rowId: row.id, text: $0)) }
            }
        }
        .padding(.vertical, 4)
        // Satır kapsayıcısında: ad, stepper veya alanlardan hangisi odaktaysa VoiceOver eylemleri orada da bulunur.
        .accessibilityElement(children: .contain)
        .accessibilityActions {
            if canMoveUp {
                Button {
                    onEvent(.moveUpTapped(rowId: row.id))
                } label: {
                    Text("routineEditor.moveUp", bundle: .module)
                }
            }
            if canMoveDown {
                Button {
                    onEvent(.moveDownTapped(rowId: row.id))
                } label: {
                    Text("routineEditor.moveDown", bundle: .module)
                }
            }
        }
    }
}

/// Başlıklı sayı alanı (yalnız rakam); aralık dışındaysa kırmızı ve altında izin verilen aralık.
private struct RoutineNumberField: View {
    let title: Text
    let accessibilityLabel: Text
    let text: String
    let placeholder: String?
    let range: ClosedRange<Int>
    let isValid: Bool
    let identifier: String
    let onChange: (String) -> Void

    var body: some View {
        let rangeText = Text(verbatim: "\(range.lowerBound)–\(range.upperBound)")
        VStack(alignment: .leading, spacing: 4) {
            title
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            SetInputField(
                field: .reps,
                text: text,
                placeholder: placeholder,
                isError: !isValid,
                label: accessibilityLabel,
                errorHint: rangeText,
                onChange: onChange
            )
            .accessibilityIdentifier(identifier)
            if !isValid {
                rangeText
                    .font(.caption)
                    .foregroundStyle(.red)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#if DEBUG
    private let previewRows = [
        RoutineEditorRowUi(
            id: 0, name: "Bench Press", targetSets: 3, showsReps: true, reps: "8", rest: "", isRepsValid: true,
            isRestValid: true),
        RoutineEditorRowUi(
            id: 1, name: "Plank", targetSets: 2, showsReps: false, reps: "", rest: "900", isRepsValid: true,
            isRestValid: false),
    ]

    #Preview("Editor · Light") {
        @Previewable @State var name = "Push Day"
        NavigationStack {
            RoutineEditorContent(
                state: RoutineEditorUiState(isNew: false, rows: previewRows), name: $name, onEvent: { _ in })
        }
    }

    #Preview("Editor · Dark") {
        @Previewable @State var name = ""
        NavigationStack {
            RoutineEditorContent(
                state: RoutineEditorUiState(isNew: true, nameError: .empty, showsNoExercisesError: true),
                name: $name,
                onEvent: { _ in }
            )
        }
        .preferredColorScheme(.dark)
    }

    #Preview("Route · Light") {
        NavigationStack { RoutineEditorScreen(route: RoutineEditorRoute(routineId: 2), dependencies: .preview) }
    }

    #Preview("Route · Dark") {
        NavigationStack { RoutineEditorScreen(route: RoutineEditorRoute(routineId: 1), dependencies: .preview) }
            .preferredColorScheme(.dark)
    }
#endif
