import SwiftUI

/// Başlat ekranının stateless içeriği: boş antrenman başlatma ve rutin kartları (başlat, düzenle, sil). Rutin
/// editörüne geçiş route'ta (`WorkoutScreen`) yapılır.
struct WorkoutStartContent: View {
    let state: WorkoutStartUiState
    let onEvent: (WorkoutStartUiEvent) -> Void
    /// Yeni rutin için `nil`, düzenleme için rutinin id'si.
    let onOpenEditor: (Int64?) -> Void

    var body: some View {
        List {
            Section {
                startEmpty
                    .listRowBackground(Color.clear)
            }
            Section {
                routines
            } header: {
                Text("workout.routines.title", bundle: .module)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .scrollContentBackground(.hidden)
        .readableContentWidth()
        .animatesListChanges(state.routines?.map(\.id))
        .screenBackground()
        .navigationTitle(AppTab.workout.title)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    onOpenEditor(nil)
                } label: {
                    Label {
                        Text("workout.newRoutine", bundle: .module)
                    } icon: {
                        Image(systemName: "plus")
                    }
                }
                .accessibilityIdentifier("newRoutineButton")
            }
        }
        .confirmationDialog(
            Text("routine.delete.title", bundle: .module),
            isPresented: Binding(
                get: { state.pendingDeletion != nil },
                set: { if !$0 { onEvent(.deleteCancelled) } }
            ),
            titleVisibility: .visible,
            presenting: state.pendingDeletion
        ) { _ in
            Button(role: .destructive) {
                onEvent(.deleteConfirmed)
            } label: {
                Text("routine.delete.confirm", bundle: .module)
            }
            Button(role: .cancel) {
                onEvent(.deleteCancelled)
            } label: {
                Text("routine.delete.cancel", bundle: .module)
            }
        } message: { routine in
            Text("routine.delete.message \(routine.name)", bundle: .module)
        }
        // Toast'tan önce: dıştaki tanımlayıcı toast'un "toastMessage" tanımlayıcısını ezmesin.
        // Kapsayıcı öğe: çocuklar kendi tanımlayıcılarını korur.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("workoutScreen")
        .toast(state.message.map { localized($0.kind.titleKey) }, id: state.message?.id) {
            onEvent(.messageShown(id: $0))
        }
    }

    private var startEmpty: some View {
        VStack(spacing: 8) {
            Image(systemName: AppTab.workout.systemImage)
                .font(.largeTitle)
                .foregroundStyle(Palette.accent)
                .accessibilityHidden(true)
            Text("workout.start.title", bundle: .module)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Text("workout.start.description", bundle: .module)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                onEvent(.startTapped)
            } label: {
                Text("workout.start", bundle: .module)
                    .font(.headline)
                    .frame(minHeight: 44)
                    .padding(.horizontal, 16)
            }
            .buttonStyle(.borderedProminent)
            .tint(Palette.accent)
            // Varsayılan beyaz yazı koyu moddaki açık vurgu zemininde okunmuyor.
            .foregroundStyle(Palette.onAccent)
            .disabled(state.isStarting)
            .padding(.top, 8)
            .accessibilityIdentifier("startWorkoutButton")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var routines: some View {
        switch state.routines {
        case nil:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 44)
        case let routines? where routines.isEmpty:
            VStack(spacing: 4) {
                Text("workout.routines.empty.title", bundle: .module)
                    .font(.headline)
                Text("workout.routines.empty.description", bundle: .module)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .accessibilityElement(children: .combine)
        case let routines?:
            ForEach(routines) { routine in
                RoutineCard(
                    routine: routine,
                    isStartDisabled: state.isStarting,
                    onStart: { onEvent(.startRoutineTapped(id: routine.id)) },
                    onEdit: { onOpenEditor(routine.id) }
                )
                // Rol `.destructive` verilmez: List satırı onaydan önce kaldırır.
                .swipeActions(allowsFullSwipe: false) {
                    Button {
                        onEvent(.deleteRoutineTapped(id: routine.id))
                    } label: {
                        Label {
                            Text("routine.delete.confirm", bundle: .module)
                        } icon: {
                            Image(systemName: "trash")
                        }
                    }
                    .tint(.red)
                    Button {
                        onOpenEditor(routine.id)
                    } label: {
                        Label {
                            Text("routineCard.edit", bundle: .module)
                        } icon: {
                            Image(systemName: "pencil")
                        }
                    }
                }
            }
        }
    }
}

extension WorkoutStartMessage.Kind {
    /// String Catalog anahtarı.
    fileprivate var titleKey: String {
        switch self {
        case .routineSaved: "workout.message.routineSaved"
        case .genericError: "error.generic"
        }
    }
}

#if DEBUG
    private let previewRoutines = [
        RoutineSummaryUi(id: 1, name: "Push Day", exerciseNames: ["Bench Press", "Overhead Press", "Dips"]),
        RoutineSummaryUi(id: 2, name: "Legs", exerciseNames: ["Squat"]),
    ]

    #Preview("Start · Light") {
        NavigationStack {
            WorkoutStartContent(
                state: WorkoutStartUiState(routines: previewRoutines), onEvent: { _ in }, onOpenEditor: { _ in })
        }
    }

    #Preview("Start · Dark") {
        NavigationStack {
            WorkoutStartContent(
                state: WorkoutStartUiState(routines: previewRoutines), onEvent: { _ in }, onOpenEditor: { _ in })
        }
        .preferredColorScheme(.dark)
    }

    #Preview("Start · No routines · Light") {
        NavigationStack {
            WorkoutStartContent(state: WorkoutStartUiState(routines: []), onEvent: { _ in }, onOpenEditor: { _ in })
        }
    }

    #Preview("Start · No routines · Dark") {
        NavigationStack {
            WorkoutStartContent(state: WorkoutStartUiState(routines: []), onEvent: { _ in }, onOpenEditor: { _ in })
        }
        .preferredColorScheme(.dark)
    }
#endif
