import SwiftUI

/// Başlat ekranının stateless içeriği: boş antrenman başlatma.
struct WorkoutStartContent: View {
    let state: WorkoutStartUiState
    let onEvent: (WorkoutStartUiEvent) -> Void

    var body: some View {
        ContentUnavailableView {
            Label {
                Text("workout.start.title", bundle: .module)
            } icon: {
                Image(systemName: AppTab.workout.systemImage)
            }
        } description: {
            Text("workout.start.description", bundle: .module)
        } actions: {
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
            .disabled(state.isStarting)
            .accessibilityIdentifier("startWorkoutButton")
        }
        .screenBackground()
        .navigationTitle(AppTab.workout.title)
        // Toast'tan önce: dıştaki tanımlayıcı toast'un "toastMessage" tanımlayıcısını ezmesin.
        // Kapsayıcı öğe: çocuklar kendi tanımlayıcılarını korur.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("workoutScreen")
        .toast(
            state.errorMessageId.map { _ in localized("error.generic") },
            id: state.errorMessageId
        ) { onEvent(.messageShown(id: $0)) }
    }
}

#if DEBUG
    #Preview("Start · Light") {
        NavigationStack { WorkoutStartContent(state: WorkoutStartUiState(), onEvent: { _ in }) }
    }

    #Preview("Start · Dark") {
        NavigationStack { WorkoutStartContent(state: WorkoutStartUiState(), onEvent: { _ in }) }
            .preferredColorScheme(.dark)
    }
#endif
