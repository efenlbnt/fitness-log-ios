import Domain
import SwiftUI

/// Çoklu seçimli egzersiz seçici (sheet içeriği): ViewModel'e bağlanan ince sarmalayıcı. "Ekle" seçilen id'leri
/// seçim sırasıyla `onDone`'a verir; kapatmak sonuç vermez. Aktif antrenmanda ve (Adım 05) rutin editöründe
/// kullanılır.
struct ExercisePickerSheet: View {
    @State private var viewModel: ExercisePickerViewModel
    private let onDone: ([Int64]) -> Void

    init(repository: any ExerciseRepository, onDone: @escaping ([Int64]) -> Void) {
        _viewModel = State(initialValue: ExercisePickerViewModel(repository: repository))
        self.onDone = onDone
    }

    var body: some View {
        ExercisePickerContent(
            state: viewModel.uiState,
            query: $viewModel.query,
            onToggle: viewModel.toggle(id:),
            onDone: { onDone(viewModel.uiState.selectedIds) }
        )
        .task { await viewModel.observeExercises() }
    }
}

/// Seçicinin stateless içeriği: arama, gruplu liste, seçim sırası rozetleri, Kapat / Ekle (n).
struct ExercisePickerContent: View {
    let state: ExercisePickerUiState
    @Binding var query: String
    let onToggle: (Int64) -> Void
    let onDone: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .searchable(text: $query, prompt: Text("exercises.search.prompt", bundle: .module))
                .screenBackground()
                .navigationTitle(Text("exercisePicker.title", bundle: .module))
                .navigationBarTitleDisplayModeInline()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button {
                            dismiss()
                        } label: {
                            Text("exercisePicker.close", bundle: .module)
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(action: onDone) {
                            state.selectedIds.isEmpty
                                ? Text("exercisePicker.add", bundle: .module)
                                : Text("exercisePicker.addCount \(state.selectedIds.count)", bundle: .module)
                        }
                        .disabled(state.selectedIds.isEmpty)
                        .accessibilityIdentifier("exercisePicker.done")
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch state.content {
        case .loading:
            ProgressView()
        case .emptyLibrary:
            ContentUnavailableView {
                Label {
                    Text("exercises.empty.title", bundle: .module)
                } icon: {
                    Image(systemName: AppTab.exercises.systemImage)
                }
            } description: {
                Text("exercisePicker.empty.description", bundle: .module)
            }
        case .noResults:
            ContentUnavailableView {
                Label {
                    Text("exercises.noResults.title", bundle: .module)
                } icon: {
                    Image(systemName: "magnifyingglass")
                }
            } description: {
                Text("exercises.noResults.description", bundle: .module)
            }
        case .sections(let sections):
            List(sections) { section in
                Section {
                    ForEach(section.items) { item in
                        row(item, order: state.selectedIds.firstIndex(of: item.id).map { $0 + 1 })
                    }
                } header: {
                    section.muscleGroup.title
                }
            }
            .scrollContentBackground(.hidden)
            .readableContentWidth()
        }
    }

    /// `order`: seçim sırası (1'den), seçili değilse `nil`.
    private func row(_ item: ExerciseListItem, order: Int?) -> some View {
        Button {
            onToggle(item.id)
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.displayName)
                    item.equipment.title
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                SelectionBadge(order: order)
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .tint(.primary)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(order != nil ? .isSelected : [])
        .accessibilityIdentifier("exercisePicker.row.\(item.id)")
    }
}

/// Seçiliyse seçim sırası yazan dolu daire, değilse boş daire.
private struct SelectionBadge: View {
    let order: Int?

    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 28

    var body: some View {
        ZStack {
            if let order {
                Circle().fill(Palette.accent)
                Text(verbatim: "\(order)")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.background)
            } else {
                Circle().strokeBorder(.secondary, lineWidth: 1.5)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

#if DEBUG
    private let previewPickerSections = [
        ExerciseSection(
            muscleGroup: .chest,
            items: [
                ExerciseListItem(id: 1, displayName: "Bench Press", equipment: .barbell, isCustom: false),
                ExerciseListItem(id: 2, displayName: "Push-Up", equipment: .bodyweight, isCustom: false),
            ]
        ),
        ExerciseSection(
            muscleGroup: .back,
            items: [ExerciseListItem(id: 3, displayName: "Pull-Up", equipment: .bodyweight, isCustom: false)]
        ),
    ]

    #Preview("Picker · Light") {
        @Previewable @State var query = ""
        ExercisePickerContent(
            state: ExercisePickerUiState(content: .sections(previewPickerSections), selectedIds: [3, 1]),
            query: $query, onToggle: { _ in }, onDone: {})
    }

    #Preview("Picker · Dark") {
        @Previewable @State var query = ""
        ExercisePickerContent(
            state: ExercisePickerUiState(content: .sections(previewPickerSections), selectedIds: []),
            query: $query, onToggle: { _ in }, onDone: {}
        )
        .preferredColorScheme(.dark)
    }

    #Preview("Picker · Route") {
        ExercisePickerSheet(repository: PreviewExerciseRepository()) { _ in }
    }
#endif
