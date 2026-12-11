import Domain
import SwiftUI

/// Aktif antrenman ekranının stateless içeriği: geçen süre, egzersiz kartları ve set tabloları, bitir/iptal
/// onayları. Egzersiz seçici route'ta (`WorkoutScreen`) açılır.
struct ActiveWorkoutContent: View {
    let workout: ActiveWorkoutUi
    let inputs: [Int64: SetInputText]
    let dialog: WorkoutDialog?
    let clock: AppClock
    let onEvent: (ActiveWorkoutUiEvent) -> Void

    var body: some View {
        Group {
            if workout.exercises.isEmpty {
                emptyState
            } else {
                list
            }
        }
        .screenBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayModeInline()
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 0) {
                    title.font(.headline)
                    ElapsedTimeText(startedAt: workout.startedAt, clock: clock)
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    onEvent(.finishTapped)
                } label: {
                    Text("workout.finish", bundle: .module)
                }
                .accessibilityIdentifier("finishWorkoutButton")
            }
        }
        .alert(
            dialog?.title ?? Text(verbatim: ""),
            isPresented: Binding(get: { dialog != nil }, set: { if !$0 { onEvent(.dialogDismissed) } }),
            presenting: dialog,
            actions: dialogActions,
            message: { $0.message }
        )
        // Kapsayıcı öğe: çocuklar kendi tanımlayıcılarını korur.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("activeWorkoutScreen")
    }

    private var title: Text {
        workout.name.map { Text(verbatim: $0) } ?? Text("workout.title", bundle: .module)
    }

    private var list: some View {
        List {
            ForEach(workout.exercises) { exercise in
                Section {
                    SetTableHeader(type: exercise.type)
                    ForEach(exercise.sets) { set in
                        setRow(set, of: exercise)
                    }
                    Button {
                        onEvent(.addSetTapped(workoutExerciseId: exercise.id))
                    } label: {
                        Label {
                            Text("workout.addSet", bundle: .module)
                        } icon: {
                            Image(systemName: "plus")
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                } header: {
                    exerciseHeader(exercise)
                }
            }
            Section {
                addExercisesButton.frame(maxWidth: .infinity)
                discardButton.frame(maxWidth: .infinity)
            }
        }
        .scrollContentBackground(.hidden)
        .readableContentWidth()
        .animatesListChanges(workout.exercises.map { [$0.id] + $0.sets.map(\.id) })
        .scrollDismissesKeyboard(.interactively)
    }

    private func setRow(_ set: SetRowUi, of exercise: ActiveExerciseUi) -> some View {
        SetRow(
            number: set.index + 1,
            type: exercise.type,
            previous: set.previous,
            hint: set.hint,
            text: inputs[set.id] ?? SetInputText(),
            missingFields: set.missingFields,
            completed: set.completed,
            identifierPrefix: "set.\(exercise.id).\(set.index)",
            onTextChange: { onEvent(.setTextChanged(setId: set.id, field: $0, text: $1)) },
            onToggleComplete: { onEvent(.completeTapped(setId: set.id)) }
        )
        .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
        .listRowBackground(set.completed ? Palette.accent.opacity(0.15) : nil)
        .swipeActions(allowsFullSwipe: true) {
            Button(role: .destructive) {
                onEvent(.deleteSetTapped(setId: set.id))
            } label: {
                Label {
                    Text("workout.deleteSet", bundle: .module)
                } icon: {
                    Image(systemName: "trash")
                }
            }
        }
    }

    private func exerciseHeader(_ exercise: ActiveExerciseUi) -> some View {
        HStack(spacing: 8) {
            Text(exercise.name)
                .font(.headline)
                .foregroundStyle(Palette.accent)
                .textCase(nil)
            Spacer(minLength: 0)
            Menu {
                Button(role: .destructive) {
                    onEvent(.removeExerciseTapped(workoutExerciseId: exercise.id))
                } label: {
                    Label {
                        Text("workout.removeExercise", bundle: .module)
                    } icon: {
                        Image(systemName: "trash")
                    }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel(Text("workout.exerciseOptions \(exercise.name)", bundle: .module))
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label {
                Text("workout.noExercises.title", bundle: .module)
            } icon: {
                Image(systemName: "dumbbell")
            }
        } description: {
            Text("workout.noExercises.description", bundle: .module)
        } actions: {
            addExercisesButton.buttonStyle(.borderedProminent).tint(Palette.accent)
                // Varsayılan beyaz yazı koyu moddaki açık vurgu zemininde okunmuyor.
                .foregroundStyle(Palette.onAccent)
            discardButton
        }
    }

    private var addExercisesButton: some View {
        Button {
            onEvent(.addExercisesTapped)
        } label: {
            Label {
                Text("workout.addExercises", bundle: .module)
            } icon: {
                Image(systemName: "plus.circle.fill")
            }
            .frame(minHeight: 44)
        }
        .accessibilityIdentifier("addExercisesButton")
    }

    private var discardButton: some View {
        Button(role: .destructive) {
            onEvent(.discardTapped)
        } label: {
            Text("workout.discard", bundle: .module).frame(minHeight: 44)
        }
        .accessibilityIdentifier("discardWorkoutButton")
    }

    @ViewBuilder
    private func dialogActions(_ dialog: WorkoutDialog) -> some View {
        switch dialog {
        case .confirmFinish:
            Button {
                onEvent(.finishConfirmed)
            } label: {
                Text("workout.finish", bundle: .module)
            }
            Button(role: .cancel) {
                onEvent(.dialogDismissed)
            } label: {
                Text("workout.dialog.cancel", bundle: .module)
            }
        case .noCompletedSets, .confirmDiscard:
            Button(role: .destructive) {
                onEvent(.discardConfirmed)
            } label: {
                Text("workout.discard.confirm", bundle: .module)
            }
            Button(role: .cancel) {
                onEvent(.dialogDismissed)
            } label: {
                dialog == .noCompletedSets
                    ? Text("workout.dialog.keep", bundle: .module) : Text("workout.dialog.cancel", bundle: .module)
            }
        }
    }
}

extension WorkoutDialog {
    fileprivate var title: Text {
        switch self {
        case .confirmFinish: Text("workout.finish.title", bundle: .module)
        case .noCompletedSets: Text("workout.noCompleted.title", bundle: .module)
        case .confirmDiscard: Text("workout.discard.title", bundle: .module)
        }
    }

    fileprivate var message: Text {
        switch self {
        case .confirmFinish(let incomplete):
            let saved = String(localized: "workout.finish.message", bundle: .module)
            guard incomplete > 0 else { return Text(verbatim: saved) }
            let deleted = String(localized: "workout.finish.incomplete \(incomplete)", bundle: .module)
            return Text(verbatim: "\(saved) \(deleted)")
        case .noCompletedSets: return Text("workout.noCompleted.message", bundle: .module)
        case .confirmDiscard: return Text("workout.discard.message", bundle: .module)
        }
    }
}

/// `startedAt`'ten beri geçen süre, saniyede bir güncellenir: "12:05" veya "1:02:03".
private struct ElapsedTimeText: View {
    let startedAt: Date
    let clock: AppClock

    var body: some View {
        TimelineView(.periodic(from: startedAt, by: 1)) { _ in
            let text = formatElapsed(seconds: Int(clock.now().timeIntervalSince(startedAt)))
            Text(verbatim: text)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text("workout.elapsed \(text)", bundle: .module))
        }
    }
}

/// Geçen süre "m:ss" veya bir saatten uzunsa "h:mm:ss"; negatif süre 0 sayılır.
func formatElapsed(seconds: Int) -> String {
    let total = max(seconds, 0)
    let hours = total / 3_600
    let minutes = total % 3_600 / 60
    let secs = total % 60
    let paddedSecs = secs < 10 ? "0\(secs)" : "\(secs)"
    guard hours > 0 else { return "\(minutes):\(paddedSecs)" }
    return "\(hours):\(minutes < 10 ? "0" : "")\(minutes):\(paddedSecs)"
}

#if DEBUG
    private let previewWorkout = ActiveWorkoutUi(
        workoutId: 1,
        name: nil,
        startedAt: Date(timeIntervalSince1970: 1_000_000),
        exercises: [
            ActiveExerciseUi(
                id: 1, name: "Bench Press", type: .weightReps,
                sets: [
                    SetRowUi(
                        id: 1, index: 0, completed: true, previous: WorkoutSet(position: 0, weightKg: 80, reps: 8),
                        hint: WorkoutSet(position: 0, weightKg: 80, reps: 8), missingFields: []),
                    SetRowUi(
                        id: 2, index: 1, completed: false, previous: WorkoutSet(position: 1, weightKg: 80, reps: 7),
                        hint: WorkoutSet(position: 1, weightKg: 80, reps: 7), missingFields: []),
                ]),
            ActiveExerciseUi(
                id: 2, name: "Plank", type: .duration,
                sets: [
                    SetRowUi(id: 3, index: 0, completed: false, previous: nil, hint: nil, missingFields: [.duration])
                ]
            ),
        ]
    )
    private let previewInputs: [Int64: SetInputText] = [
        1: SetInputText(WorkoutSet(position: 0, weightKg: 82.5, reps: 8), unit: .kg, locale: .current)
    ]
    private let previewClock = AppClock.fixed(Date(timeIntervalSince1970: 1_000_000 + 754))

    #Preview("Active · Light") {
        NavigationStack {
            ActiveWorkoutContent(
                workout: previewWorkout, inputs: previewInputs, dialog: nil, clock: previewClock, onEvent: { _ in })
        }
    }

    #Preview("Active · Dark") {
        NavigationStack {
            ActiveWorkoutContent(
                workout: previewWorkout, inputs: previewInputs, dialog: nil, clock: previewClock, onEvent: { _ in })
        }
        .preferredColorScheme(.dark)
    }

    #Preview("Active · Empty") {
        NavigationStack {
            ActiveWorkoutContent(
                workout: ActiveWorkoutUi(workoutId: 1, name: "Push", startedAt: .now, exercises: []),
                inputs: [:], dialog: nil, clock: .system, onEvent: { _ in })
        }
    }
#endif
