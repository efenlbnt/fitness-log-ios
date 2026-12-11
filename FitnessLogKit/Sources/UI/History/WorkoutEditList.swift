import Domain
import SwiftUI

/// Düzenleme modu: ad ve not alanları, egzersiz başına set değerleri (süre saniye), set ekle/sil (kaydırarak),
/// egzersiz çıkar. Egzersiz ekleme ve tarih değiştirme yok (spec §7).
struct WorkoutEditList: View {
    let edit: WorkoutEditUi
    let name: String
    let note: String
    let inputs: [Int64: SetInputText]
    let onEvent: (WorkoutDetailUiEvent) -> Void

    var body: some View {
        List {
            Section {
                LimitedTextField(
                    text: name, limit: WorkoutTextLimits.nameMaxLength, axis: .horizontal,
                    label: Text("workoutDetail.edit.name", bundle: .module),
                    prompt: Text("history.defaultName", bundle: .module)
                ) { onEvent(.nameChanged($0)) }
                .accessibilityIdentifier("workoutEdit.name")
            } header: {
                Text("workoutDetail.edit.name", bundle: .module)
            }
            Section {
                LimitedTextField(
                    text: note, limit: WorkoutTextLimits.noteMaxLength, axis: .vertical,
                    label: Text("workoutDetail.edit.note", bundle: .module), prompt: nil
                ) { onEvent(.noteChanged($0)) }
                .lineLimit(3...)
                .accessibilityIdentifier("workoutEdit.note")
            } header: {
                Text("workoutDetail.edit.note", bundle: .module)
            } footer: {
                Text(verbatim: "\(note.count)/\(WorkoutTextLimits.noteMaxLength)")
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityLabel(
                        Text("text.counter \(note.count) \(WorkoutTextLimits.noteMaxLength)", bundle: .module))
            }
            ForEach(edit.exercises) { exercise in
                exerciseSection(exercise)
            }
        }
        .scrollContentBackground(.hidden)
        .readableContentWidth()
        .animatesListChanges(edit.exercises.map { [$0.id] + $0.sets.map(\.id) })
        .scrollDismissesKeyboard(.interactively)
    }

    private func exerciseSection(_ exercise: EditExerciseUi) -> some View {
        Section {
            SetTableHeader(type: exercise.type, isEditing: true)
            ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                EditSetRow(
                    number: index + 1,
                    type: exercise.type,
                    text: inputs[set.id] ?? SetInputText(),
                    missingFields: set.missingFields,
                    identifierPrefix: "editSet.\(exercise.id).\(index)",
                    onTextChange: { onEvent(.setTextChanged(setId: set.id, field: $0, text: $1)) }
                )
                .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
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
            .accessibilityIdentifier("workoutEdit.addSet.\(exercise.id)")
        } header: {
            exerciseHeader(exercise)
        }
    }

    private func exerciseHeader(_ exercise: EditExerciseUi) -> some View {
        HStack(spacing: 8) {
            Text(verbatim: exercise.name)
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
}

/// En fazla `limit` karakter kabul eden metin alanı. Metnin sahibi çağırandır; fazlası alanın kendi durumunda
/// kesilir (çağıranın setter'ında kesilseydi `TextField` reddedilen metni göstermeye devam ederdi; bkz.
/// `SetInputField`).
private struct LimitedTextField: View {
    let text: String
    let limit: Int
    let axis: Axis
    let label: Text
    let prompt: Text?
    let onChange: (String) -> Void

    @State private var draft: String

    init(
        text: String, limit: Int, axis: Axis, label: Text, prompt: Text?, onChange: @escaping (String) -> Void
    ) {
        self.text = text
        self.limit = limit
        self.axis = axis
        self.label = label
        self.prompt = prompt
        self.onChange = onChange
        _draft = State(initialValue: text)
    }

    var body: some View {
        TextField(text: $draft, prompt: prompt, axis: axis) { label }
            .onChange(of: draft) { _, new in
                if new.count > limit {
                    draft = String(new.prefix(limit))  // Bu değişiklik de buraya gelir ve bildirilir.
                } else if new != text {
                    onChange(new)
                }
            }
            .onChange(of: text) { _, new in if draft != new { draft = new } }
    }
}

#if DEBUG
    private let previewEdit = WorkoutEditUi(exercises: [
        EditExerciseUi(
            id: 1, name: "Bench Press", type: .weightReps,
            sets: [EditSetUi(id: 1), EditSetUi(id: 2), EditSetUi(id: -1, missingFields: [.weight])]),
        EditExerciseUi(id: 2, name: "Plank", type: .duration, sets: [EditSetUi(id: 3)]),
    ])
    private let previewInputs: [Int64: SetInputText] = [
        1: SetInputText(WorkoutSet(position: 0, weightKg: 80, reps: 8), unit: .kg, locale: .current),
        2: SetInputText(WorkoutSet(position: 1, weightKg: 82.5, reps: 8), unit: .kg, locale: .current),
        -1: SetInputText(WorkoutSet(position: 2, reps: 6), unit: .kg, locale: .current),
        3: SetInputText(WorkoutSet(position: 0, durationSec: 90), unit: .kg, locale: .current),
    ]

    #Preview("Edit · Light") {
        NavigationStack {
            WorkoutEditList(
                edit: previewEdit, name: "Push Day", note: "Felt strong today.", inputs: previewInputs,
                onEvent: { _ in })
        }
    }

    #Preview("Edit · Dark") {
        NavigationStack {
            WorkoutEditList(edit: previewEdit, name: "", note: "", inputs: previewInputs, onEvent: { _ in })
        }
        .preferredColorScheme(.dark)
    }
#endif
