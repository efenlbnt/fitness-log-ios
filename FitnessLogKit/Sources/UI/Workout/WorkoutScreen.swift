import Domain
import SwiftUI

/// Antrenman sekmesi: devam eden antrenman yoksa başlat ekranı, varsa aktif antrenman ekranı. Aktif antrenman
/// veritabanından izlenir; uygulama öldürülüp açılınca kaldığı yerden sürer. Egzersiz seçici, rutin editörüne geçiş
/// ve mesajlar (ör. bitirince "Antrenman kaydedildi" + "Rutin olarak kaydet", başlat ekranına geçişte de görünür;
/// yeni rekor varsa önce rekor kutlaması) burada bağlanır.
struct WorkoutScreen: View {
    @State private var activeViewModel: ActiveWorkoutViewModel
    @State private var startViewModel: WorkoutStartViewModel
    @State private var editorRoute: RoutineEditorRoute?
    private let dependencies: AppDependencies

    @Environment(\.weightUnit) private var weightUnit

    init(dependencies: AppDependencies) {
        _activeViewModel = State(
            initialValue: ActiveWorkoutViewModel(
                repository: dependencies.workoutRepository,
                clock: dependencies.clock,
                restTimer: dependencies.restTimer,
                settingsRepository: dependencies.settingsRepository
            )
        )
        _startViewModel = State(
            initialValue: WorkoutStartViewModel(
                workoutRepository: dependencies.workoutRepository,
                routineRepository: dependencies.routineRepository,
                clock: dependencies.clock,
                notificationScheduler: dependencies.restNotificationScheduler
            )
        )
        self.dependencies = dependencies
    }

    var body: some View {
        let state = activeViewModel.uiState
        content(state)
            .sheet(
                isPresented: Binding(
                    get: { state.isPickerPresented },
                    set: { if !$0 { activeViewModel.onEvent(.pickerDismissed) } }
                )
            ) {
                ExercisePickerSheet(repository: dependencies.exerciseRepository) {
                    activeViewModel.onEvent(.exercisesPicked($0))
                }
            }
            .toast(
                state.message.map { localized($0.kind.titleKey) },
                id: state.message?.id,
                // Eylemli mesaj zamanla kapanmaz (WCAG zaman sınırı); kapatma düğmesi veya kaydırma ile kapanır.
                duration: state.message?.kind.isWorkoutSaved == true ? nil : .seconds(3),
                action: saveAsRoutineAction(for: state)
            ) {
                activeViewModel.onEvent(.messageShown(id: $0))
            }
            .recordCelebrationSheet(state.celebration) { activeViewModel.onEvent(.celebrationDismissed) }
            .routineNameSheet(
                isPresented: startViewModel.uiState.saveAsRoutine != nil,
                name: $startViewModel.routineName,
                error: startViewModel.uiState.saveAsRoutine?.nameError,
                onSave: { startViewModel.onEvent(.saveAsRoutineConfirmed) },
                onCancel: { startViewModel.onEvent(.saveAsRoutineDismissed) }
            )
            .navigationDestination(item: $editorRoute) { route in
                RoutineEditorScreen(route: route, dependencies: dependencies)
            }
            .onChange(of: weightUnit, initial: true) { _, unit in activeViewModel.onEvent(.weightUnitChanged(unit)) }
            .task { await activeViewModel.observeActiveWorkout() }
            .task { await startViewModel.observeRoutines() }
    }

    /// "Antrenman kaydedildi" mesajındaki "Rutin olarak kaydet" eylemi; basınca mesaj kapanır, ad sheet'i açılır.
    private func saveAsRoutineAction(for state: ActiveWorkoutUiState) -> ToastAction? {
        guard let offer = state.saveAsRoutineOffer, let messageId = state.message?.id else { return nil }
        return ToastAction(label: localized("workout.saveAsRoutine"), accessibilityIdentifier: "saveAsRoutine") {
            activeViewModel.onEvent(.messageShown(id: messageId))
            startViewModel.onEvent(.saveAsRoutineTapped(workoutId: offer.workoutId, name: offer.name))
        }
    }

    @ViewBuilder
    private func content(_ state: ActiveWorkoutUiState) -> some View {
        switch state.content {
        case .loading:
            ProgressView()
                .screenBackground()
                .navigationTitle(AppTab.workout.title)
                .accessibilityIdentifier("workoutScreen")
        case .noActiveWorkout:
            WorkoutStartContent(
                state: startViewModel.uiState,
                onEvent: startViewModel.onEvent,
                onOpenEditor: { editorRoute = RoutineEditorRoute(routineId: $0) }
            )
        case .active(let workout):
            ActiveWorkoutContent(
                workout: workout,
                inputs: activeViewModel.inputs,
                dialog: state.dialog,
                clock: dependencies.clock,
                onEvent: activeViewModel.onEvent
            )
        }
    }
}

extension WorkoutMessage.Kind {
    fileprivate var isWorkoutSaved: Bool {
        if case .workoutSaved = self { true } else { false }
    }

    /// String Catalog anahtarı.
    fileprivate var titleKey: String {
        switch self {
        case .workoutSaved: "workout.message.saved"
        case .genericError: "error.generic"
        }
    }
}

#if DEBUG
    #Preview("Route · Light") {
        NavigationStack { WorkoutScreen(dependencies: .preview) }
    }

    #Preview("Route · Dark") {
        NavigationStack { WorkoutScreen(dependencies: .preview) }
            .preferredColorScheme(.dark)
    }

    #Preview("Route · iPad", traits: .fixedLayout(width: 1180, height: 820)) {
        NavigationStack { WorkoutScreen(dependencies: .preview) }
    }

    #Preview("Route · Landscape · Dark", traits: .fixedLayout(width: 874, height: 402)) {
        NavigationStack { WorkoutScreen(dependencies: .preview) }
            .preferredColorScheme(.dark)
    }
#endif
