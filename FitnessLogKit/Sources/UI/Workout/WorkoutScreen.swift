import Domain
import SwiftUI

/// Antrenman sekmesi: devam eden antrenman yoksa başlat ekranı, varsa aktif antrenman ekranı. Aktif antrenman
/// veritabanından izlenir; uygulama öldürülüp açılınca kaldığı yerden sürer. Egzersiz seçici ve mesajlar
/// (ör. bitirince "Antrenman kaydedildi", başlat ekranına geçişte de görünür) burada bağlanır.
struct WorkoutScreen: View {
    @State private var activeViewModel: ActiveWorkoutViewModel
    @State private var startViewModel: WorkoutStartViewModel
    private let exerciseRepository: any ExerciseRepository
    private let clock: AppClock

    init(dependencies: AppDependencies) {
        _activeViewModel = State(
            initialValue: ActiveWorkoutViewModel(
                repository: dependencies.workoutRepository,
                clock: dependencies.clock,
                restTimer: dependencies.restTimer
            )
        )
        _startViewModel = State(
            initialValue: WorkoutStartViewModel(
                repository: dependencies.workoutRepository,
                clock: dependencies.clock,
                notificationScheduler: dependencies.restNotificationScheduler
            )
        )
        exerciseRepository = dependencies.exerciseRepository
        clock = dependencies.clock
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
                ExercisePickerSheet(repository: exerciseRepository) {
                    activeViewModel.onEvent(.exercisesPicked($0))
                }
            }
            .toast(state.message.map { localized($0.kind.titleKey) }, id: state.message?.id) {
                activeViewModel.onEvent(.messageShown(id: $0))
            }
            .task { await activeViewModel.observeActiveWorkout() }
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
            WorkoutStartContent(state: startViewModel.uiState, onEvent: startViewModel.onEvent)
        case .active(let workout):
            ActiveWorkoutContent(
                workout: workout,
                inputs: activeViewModel.inputs,
                dialog: state.dialog,
                clock: clock,
                onEvent: activeViewModel.onEvent
            )
        }
    }
}

extension WorkoutMessage.Kind {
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
#endif
