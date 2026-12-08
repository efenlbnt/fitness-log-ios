import Domain
import SwiftUI

/// Özel egzersiz ekle/düzenle formunun stateless içeriği; sheet içinde gösterilir. Form durumu `state`'te, ad
/// metni `name`'de (ViewModel'in senkron alanı) gelir.
struct ExerciseEditorSheet: View {
    let state: ExerciseEditorState
    @Binding var name: String
    let onEvent: (ExerciseEditorEvent) -> Void

    var body: some View {
        NavigationStack {
            Form {
                nameSection
                Section {
                    picker(
                        "exerciseEditor.muscleGroup.label",
                        selection: state.muscleGroup,
                        options: MuscleGroup.allCases,
                        label: \.title,
                        onSelect: { onEvent(.muscleGroupChanged($0)) }
                    )
                    picker(
                        "exerciseEditor.equipment.label",
                        selection: state.equipment,
                        options: Equipment.allCases,
                        label: \.title,
                        onSelect: { onEvent(.equipmentChanged($0)) }
                    )
                    Picker(selection: Binding(get: { state.type }, set: { onEvent(.typeChanged($0)) })) {
                        ForEach(ExerciseType.allCases, id: \.self) { $0.title.tag($0) }
                    } label: {
                        Text("exerciseEditor.type.label", bundle: .module)
                    }
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        if state.isMuscleGroupMissing {
                            errorText(Text("exerciseEditor.muscleGroup.missing", bundle: .module))
                        }
                        if state.isEquipmentMissing {
                            errorText(Text("exerciseEditor.equipment.missing", bundle: .module))
                        }
                    }
                }
            }
            .navigationTitle(
                state.mode == .add
                    ? Text("exerciseEditor.title.add", bundle: .module)
                    : Text("exerciseEditor.title.edit", bundle: .module)
            )
            .navigationBarTitleDisplayModeInline()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        onEvent(.dismissed)
                    } label: {
                        Text("exerciseEditor.cancel", bundle: .module)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        onEvent(.saveTapped)
                    } label: {
                        Text("exerciseEditor.save", bundle: .module)
                    }
                    .accessibilityIdentifier("exerciseEditor.save")
                }
            }
        }
    }

    private var nameSection: some View {
        Section {
            TextField(text: $name) {
                Text("exerciseEditor.name.label", bundle: .module)
            }
            .submitLabel(.done)
            .accessibilityIdentifier("exerciseEditor.name")
        } footer: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let error = state.nameError {
                    errorText(nameErrorText(error))
                        .accessibilityIdentifier("exerciseEditor.nameError")
                }
                Spacer(minLength: 0)
                counter
            }
        }
    }

    /// Kırpılmış ad uzunluğu; sınır aşılınca kırmızı (doğrulama kaydederken yapılır).
    private var counter: some View {
        let length = name.trimmingCharacters(in: .whitespacesAndNewlines).count
        return Text(verbatim: "\(length)/\(exerciseNameMaxLength)")
            .monospacedDigit()
            .foregroundStyle(length > exerciseNameMaxLength ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
            .accessibilityLabel(Text("exerciseEditor.name.counter \(length) \(exerciseNameMaxLength)", bundle: .module))
    }

    private func nameErrorText(_ error: ExerciseNameError) -> Text {
        switch error {
        case .blank: Text("exerciseEditor.name.error.blank", bundle: .module)
        case .tooLong: Text("exerciseEditor.name.error.tooLong \(exerciseNameMaxLength)", bundle: .module)
        case .duplicate: Text("exerciseEditor.name.error.duplicate", bundle: .module)
        }
    }

    private func errorText(_ text: Text) -> some View {
        text.foregroundStyle(.red)
    }

    /// Başta seçimsiz ("Seç") açılan, zorunlu tek seçimli alan.
    private func picker<Option: Hashable>(
        _ titleKey: LocalizedStringKey,
        selection: Option?,
        options: [Option],
        label: KeyPath<Option, Text>,
        onSelect: @escaping (Option) -> Void
    ) -> some View {
        Picker(selection: Binding(get: { selection }, set: { if let option = $0 { onSelect(option) } })) {
            if selection == nil {
                Text("exerciseEditor.select", bundle: .module).tag(Option?.none)
            }
            ForEach(options, id: \.self) { $0[keyPath: label].tag(Option?.some($0)) }
        } label: {
            Text(titleKey, bundle: .module)
        }
    }
}

extension View {
    /// iOS'ta başlığı satır içi gösterir; `swift test`'in derlendiği macOS'ta yok sayılır.
    fileprivate func navigationBarTitleDisplayModeInline() -> some View {
        #if os(iOS)
            navigationBarTitleDisplayMode(.inline)
        #else
            self
        #endif
    }
}

#if DEBUG
    #Preview("Editor · Empty · Light") {
        @Previewable @State var name = ""
        ExerciseEditorSheet(state: ExerciseEditorState(mode: .add), name: $name, onEvent: { _ in })
    }

    #Preview("Editor · Empty · Dark") {
        @Previewable @State var name = ""
        ExerciseEditorSheet(state: ExerciseEditorState(mode: .add), name: $name, onEvent: { _ in })
            .preferredColorScheme(.dark)
    }

    #Preview("Editor · Errors · Light") {
        @Previewable @State var name = "Bench Press"
        ExerciseEditorSheet(
            state: ExerciseEditorState(
                mode: .add, nameError: .duplicate, isMuscleGroupMissing: true, isEquipmentMissing: true),
            name: $name,
            onEvent: { _ in }
        )
    }

    #Preview("Editor · Errors · Dark") {
        @Previewable @State var name = ""
        ExerciseEditorSheet(
            state: ExerciseEditorState(
                mode: .edit(id: 5), muscleGroup: .fullBody, equipment: .other, nameError: .blank),
            name: $name,
            onEvent: { _ in }
        )
        .preferredColorScheme(.dark)
    }
#endif
