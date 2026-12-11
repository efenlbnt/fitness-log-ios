import Domain
import SwiftUI

/// Egzersizler sekmesi: ViewModel'e bağlanan ince sarmalayıcı.
struct ExercisesScreen: View {
    @State private var viewModel: ExercisesViewModel

    init(repository: any ExerciseRepository) {
        _viewModel = State(initialValue: ExercisesViewModel(repository: repository))
    }

    var body: some View {
        ExercisesContent(
            state: viewModel.uiState,
            query: $viewModel.query,
            editorName: $viewModel.editorName,
            onEvent: viewModel.onEvent
        )
        .task { await viewModel.observeExercises() }
    }
}

/// Egzersiz kütüphanesinin stateless içeriği: arama, kas grubu filtresi, gruplu liste, özel egzersiz
/// ekle/düzenle sheet'i, silme onayı ve mesajlar.
struct ExercisesContent: View {
    let state: ExercisesUiState
    @Binding var query: String
    @Binding var editorName: String
    let onEvent: (ExercisesUiEvent) -> Void

    var body: some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                if state.content != .loading && state.content != .emptyLibrary {
                    MuscleGroupFilterBar(selected: state.selectedMuscleGroup) {
                        onEvent(.muscleGroupTapped($0))
                    }
                }
            }
            .searchable(text: $query, prompt: Text("exercises.search.prompt", bundle: .module))
            .screenBackground()
            .navigationTitle(AppTab.exercises.title)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        onEvent(.addTapped)
                    } label: {
                        Label {
                            Text("exercises.add", bundle: .module)
                        } icon: {
                            Image(systemName: "plus")
                        }
                    }
                    .accessibilityIdentifier("addExerciseButton")
                }
            }
            .sheet(item: Binding(get: { state.editor }, set: { if $0 == nil { onEvent(.editor(.dismissed)) } })) {
                ExerciseEditorSheet(state: $0, name: $editorName) { onEvent(.editor($0)) }
            }
            .confirmationDialog(
                Text("exercises.delete.title", bundle: .module),
                isPresented: Binding(
                    get: { state.pendingDeletionId != nil },
                    set: { if !$0 { onEvent(.deleteCancelled) } }
                ),
                titleVisibility: .visible
            ) {
                Button(role: .destructive) {
                    onEvent(.deleteConfirmed)
                } label: {
                    Text("exercises.delete", bundle: .module)
                }
                Button(role: .cancel) {
                    onEvent(.deleteCancelled)
                } label: {
                    Text("exercises.delete.cancel", bundle: .module)
                }
            } message: {
                Text("exercises.delete.message", bundle: .module)
            }
            // Toast'tan önce: dıştaki tanımlayıcı toast'un "toastMessage" tanımlayıcısını ezmesin.
            .accessibilityIdentifier("exercisesScreen")
            .toast(state.message.map { localized($0.kind.titleKey) }, id: state.message?.id) {
                onEvent(.messageShown(id: $0))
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
                Text("exercises.empty.description", bundle: .module)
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
                        if item.isCustom {
                            customRow(item)
                        } else {
                            ExerciseRow(item: item)
                        }
                    }
                } header: {
                    section.muscleGroup.title
                }
            }
            .scrollContentBackground(.hidden)
            .readableContentWidth()
        }
    }

    /// Özel egzersiz satırı: dokununca düzenler; kaydırma eylemleri (VoiceOver'da özel eylem olarak da
    /// erişilebilir) düzenle ve sil.
    private func customRow(_ item: ExerciseListItem) -> some View {
        Button {
            onEvent(.exerciseTapped(id: item.id))
        } label: {
            ExerciseRow(item: item)
        }
        .tint(.primary)
        // Rol `.destructive` verilmez: List satırı onaydan önce kaldırır.
        .swipeActions(allowsFullSwipe: false) {
            Button {
                onEvent(.deleteRequested(id: item.id))
            } label: {
                Label {
                    Text("exercises.delete", bundle: .module)
                } icon: {
                    Image(systemName: "trash")
                }
            }
            .tint(.red)
            Button {
                onEvent(.exerciseTapped(id: item.id))
            } label: {
                Label {
                    Text("exercises.edit", bundle: .module)
                } icon: {
                    Image(systemName: "pencil")
                }
            }
        }
    }
}

extension ExercisesMessage.Kind {
    /// String Catalog anahtarı.
    fileprivate var titleKey: String {
        switch self {
        case .exerciseDeleted: "exercises.message.deleted"
        case .exerciseArchived: "exercises.message.archived"
        case .genericError: "error.generic"
        }
    }
}

/// Liste üstündeki yatay kaydırmalı, tek seçimli kas grubu chip'leri.
private struct MuscleGroupFilterBar: View {
    let selected: MuscleGroup?
    let onTap: (MuscleGroup) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(MuscleGroup.allCases, id: \.self) { group in
                    chip(group, isSelected: group == selected)
                }
            }
            .padding(.horizontal, 16)
        }
        .readableContentWidth()
        .background(Palette.background)
    }

    private func chip(_ group: MuscleGroup, isSelected: Bool) -> some View {
        Button {
            onTap(group)
        } label: {
            group.title
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isSelected ? Palette.background : .primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(isSelected ? Palette.accent : Color.secondary.opacity(0.15), in: .capsule)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("muscleFilter.\(group.rawValue)")
    }
}

private struct ExerciseRow: View {
    let item: ExerciseListItem

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.displayName)
                item.equipment.title
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if item.isCustom {
                Text("exercises.custom", bundle: .module)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Palette.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Palette.accent.opacity(0.15), in: .capsule)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("exerciseRow.\(item.id)")
    }
}

#if DEBUG
    private let previewSections = [
        ExerciseSection(
            muscleGroup: .chest,
            items: [
                ExerciseListItem(id: 1, displayName: "Bench Press", equipment: .barbell, isCustom: false),
                ExerciseListItem(id: 2, displayName: "Push-Up", equipment: .bodyweight, isCustom: false),
            ]
        ),
        ExerciseSection(
            muscleGroup: .fullBody,
            items: [ExerciseListItem(id: 5, displayName: "Sled Push", equipment: .other, isCustom: true)]
        ),
    ]

    #Preview("Content · Light") {
        @Previewable @State var query = ""
        NavigationStack {
            ExercisesContent(
                state: ExercisesUiState(selectedMuscleGroup: .chest, content: .sections(previewSections)),
                query: $query,
                editorName: .constant(""),
                onEvent: { _ in }
            )
        }
    }

    #Preview("Content · Dark") {
        @Previewable @State var query = ""
        NavigationStack {
            ExercisesContent(
                state: ExercisesUiState(selectedMuscleGroup: nil, content: .sections(previewSections)),
                query: $query,
                editorName: .constant(""),
                onEvent: { _ in }
            )
        }
        .preferredColorScheme(.dark)
    }

    #Preview("No results · Light") {
        @Previewable @State var query = "xyz"
        NavigationStack {
            ExercisesContent(
                state: ExercisesUiState(selectedMuscleGroup: .calves, content: .noResults),
                query: $query,
                editorName: .constant(""),
                onEvent: { _ in }
            )
        }
    }

    #Preview("Empty library · Light") {
        @Previewable @State var query = ""
        NavigationStack {
            ExercisesContent(
                state: ExercisesUiState(selectedMuscleGroup: nil, content: .emptyLibrary),
                query: $query,
                editorName: .constant(""),
                onEvent: { _ in }
            )
        }
    }

    #Preview("Empty library · Dark") {
        @Previewable @State var query = ""
        NavigationStack {
            ExercisesContent(
                state: ExercisesUiState(selectedMuscleGroup: nil, content: .emptyLibrary),
                query: $query,
                editorName: .constant(""),
                onEvent: { _ in }
            )
        }
        .preferredColorScheme(.dark)
    }

    #Preview("Route") {
        NavigationStack { ExercisesScreen(repository: PreviewExerciseRepository()) }
    }

    #Preview("Route · iPad", traits: .fixedLayout(width: 1180, height: 820)) {
        NavigationStack { ExercisesScreen(repository: PreviewExerciseRepository()) }
    }

    #Preview("Route · Landscape · Dark", traits: .fixedLayout(width: 874, height: 402)) {
        NavigationStack { ExercisesScreen(repository: PreviewExerciseRepository()) }
            .preferredColorScheme(.dark)
    }
#endif
