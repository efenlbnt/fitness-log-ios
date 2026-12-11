import Domain
import SwiftUI

// Set tablosunun parçaları: liste satırı olarak kullanılan başlık ve set satırı (aktif antrenman; Adım 06'da
// geçmiş düzenleme). Başlık ve satır aynı sütun genişliklerini kullanır; "Önceki" sütunu kalan alanı alır.

private enum SetTableLayout {
    static let spacing: CGFloat = 8
    static let numberWidth: CGFloat = 32
    static let fieldWidth: CGFloat = 64
    static let checkWidth: CGFloat = 44
}

/// Sütun başlıkları: Set · Önceki · tipe göre alanlar · (tik). Düzenlemede (`isEditing`, `EditSetRow` ile) ve
/// erişilebilirlik yazı boyutlarında (`SetRow` alanları ikinci satırda) "Önceki" ve tik sütunu yoktur, alanlar kalan
/// genişliği paylaşır.
struct SetTableHeader: View {
    let type: ExerciseType
    var isEditing = false

    @Environment(\.weightUnit) private var weightUnit
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var numberWidth = SetTableLayout.numberWidth
    @ScaledMetric(relativeTo: .body) private var fieldWidth = SetTableLayout.fieldWidth
    @ScaledMetric(relativeTo: .body) private var checkWidth = SetTableLayout.checkWidth

    var body: some View {
        let hidesPreviousAndCheck = isEditing || dynamicTypeSize.isAccessibilitySize
        HStack(spacing: SetTableLayout.spacing) {
            Text("set.column.set", bundle: .module).frame(width: numberWidth)
            if !hidesPreviousAndCheck {
                Text("set.column.previous", bundle: .module).frame(maxWidth: .infinity)
            }
            switch type {
            case .weightReps, .bodyweightReps:
                weightColumnTitle
                    .frame(width: hidesPreviousAndCheck ? nil : fieldWidth).frame(
                        maxWidth: hidesPreviousAndCheck ? .infinity : nil)
                Text("set.column.reps", bundle: .module)
                    .frame(width: hidesPreviousAndCheck ? nil : fieldWidth).frame(
                        maxWidth: hidesPreviousAndCheck ? .infinity : nil)
            case .duration:
                Text("set.column.duration", bundle: .module)
                    .frame(width: hidesPreviousAndCheck ? nil : fieldWidth * 2 + SetTableLayout.spacing)
                    .frame(maxWidth: hidesPreviousAndCheck ? .infinity : nil)
            }
            if !hidesPreviousAndCheck {
                Color.clear.frame(width: checkWidth, height: 1)
            }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .accessibilityHidden(true)  // Her alanın kendi etiketi var.
    }

    /// Birim etiketi: "kg" / "lb"; vücut ağırlığında ek ağırlık "+kg".
    private var weightColumnTitle: Text {
        type == .bodyweightReps
            ? Text("set.column.addedWeight \(weightUnit.symbol)", bundle: .module) : Text(verbatim: weightUnit.symbol)
    }
}

/// Bir set satırı: numara, "Önceki", tipe göre giriş alanları ve tamamla tiki.
struct SetRow: View {
    /// 1'den başlayan set numarası.
    let number: Int
    let type: ExerciseType
    /// "Önceki" sütunu; bkz. `ActiveWorkout.previousSet(exerciseId:setIndex:)`.
    let previous: WorkoutSet?
    /// Boş alanlarda yer tutucu; bkz. `ActiveWorkout.hint(for:setIndex:)`.
    let hint: WorkoutSet?
    let text: SetInputText
    let missingFields: Set<SetField>
    let completed: Bool
    /// Alan ve tik tanımlayıcılarının öneki; ör. `set.<workoutExerciseId>.<index>` → `….weight`, `….complete`.
    let identifierPrefix: String
    let onTextChange: (SetField, String) -> Void
    let onToggleComplete: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.weightUnit) private var weightUnit
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var numberWidth = SetTableLayout.numberWidth
    @ScaledMetric(relativeTo: .body) private var fieldWidth = SetTableLayout.fieldWidth
    @ScaledMetric(relativeTo: .body) private var checkWidth = SetTableLayout.checkWidth

    var body: some View {
        // Erişilebilirlik yazı boyutlarında tek satıra sığmıyor (alanlar ve tik ekrandan taşıyordu): alanlar ikinci
        // satıra iner ve kalan genişliği paylaşır (başlık da aynı düzene geçer).
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: SetTableLayout.spacing) {
                HStack(spacing: SetTableLayout.spacing) {
                    numberText
                    previousText
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    completeButton
                }
                HStack(spacing: SetTableLayout.spacing) {
                    Color.clear.frame(width: numberWidth, height: 1)
                    fields(width: nil)
                }
            }
        } else {
            HStack(spacing: SetTableLayout.spacing) {
                numberText
                previousText
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
                fields(width: fieldWidth)
                completeButton
            }
        }
    }

    private var numberText: some View {
        Text(verbatim: "\(number)")
            .font(.body.weight(.semibold))
            .monospacedDigit()
            .frame(width: numberWidth)
            .accessibilityHidden(true)
    }

    private func fields(width: CGFloat?) -> some View {
        SetValueFields(
            number: number, type: type, hint: hint, text: text, missingFields: missingFields,
            identifierPrefix: identifierPrefix, fieldWidth: width, onTextChange: onTextChange)
    }

    private var completeButton: some View {
        CompleteSetButton(completed: completed, action: onToggleComplete)
            .frame(width: checkWidth)
            .accessibilityIdentifier("\(identifierPrefix).complete")
    }

    private var previousText: Text { setValuesText(previous, type: type, unit: weightUnit, locale: locale) }
}

/// Setin değerleri tipine göre, ağırlık `unit` biriminde: "80 kg × 8", "+10 kg × 8", "8 tekrar" ya da "1:30"; değer
/// yoksa "—". "Önceki" sütunu ve Geçmiş detayı kullanır.
func setValuesText(_ set: WorkoutSet?, type: ExerciseType, unit: WeightUnit, locale: Locale) -> Text {
    let weight = set?.weightKg.map { SetInputFormat.formatWeight($0, unit: unit, locale: locale) }
    let reps = set?.reps
    switch type {
    case .duration:
        if let duration = set?.durationSec { return Text(verbatim: SetInputFormat.formatDuration(duration)) }
    case .weightReps:
        if let weight, let reps {
            return Text("set.values.weightReps \(weight) \(unit.symbol) \(reps)", bundle: .module)
        }
    case .bodyweightReps:
        if let weight, let reps, set?.weightKg ?? 0 > 0 {
            return Text("set.values.addedWeightReps \(weight) \(unit.symbol) \(reps)", bundle: .module)
        }
        if let reps { return Text("set.values.reps \(reps)", bundle: .module) }
    }
    return Text(verbatim: "—")
}

/// Düzenleme set satırı (Geçmiş): numara ve tipe göre giriş alanları; "Önceki" ve tamamla tiki yok (bitmiş
/// antrenmanın her seti tamamlanmıştır). Başlık: `SetTableHeader(type:isEditing: true)`.
struct EditSetRow: View {
    /// 1'den başlayan set numarası.
    let number: Int
    let type: ExerciseType
    let text: SetInputText
    let missingFields: Set<SetField>
    /// Alan tanımlayıcılarının öneki; ör. `editSet.<workoutExerciseId>.<index>` → `….weight`.
    let identifierPrefix: String
    let onTextChange: (SetField, String) -> Void

    @ScaledMetric(relativeTo: .body) private var numberWidth = SetTableLayout.numberWidth

    var body: some View {
        HStack(spacing: SetTableLayout.spacing) {
            Text(verbatim: "\(number)")
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .frame(width: numberWidth)
                .accessibilityHidden(true)
            SetValueFields(
                number: number, type: type, hint: nil, text: text, missingFields: missingFields,
                identifierPrefix: identifierPrefix, fieldWidth: nil, onTextChange: onTextChange)
        }
    }
}

/// Set satırlarının tipe göre giriş alanları (`SetRow` ve `EditSetRow` ortak).
private struct SetValueFields: View {
    let number: Int
    let type: ExerciseType
    let hint: WorkoutSet?
    let text: SetInputText
    let missingFields: Set<SetField>
    let identifierPrefix: String
    /// Alan genişliği; `nil` = alanlar kalan genişliği paylaşır.
    let fieldWidth: CGFloat?
    let onTextChange: (SetField, String) -> Void

    @Environment(\.locale) private var locale
    @Environment(\.weightUnit) private var weightUnit

    var body: some View {
        switch type {
        case .weightReps, .bodyweightReps:
            field(
                .weight,
                placeholder: hint?.weightKg.map { SetInputFormat.formatWeight($0, unit: weightUnit, locale: locale) }
            )
            .frame(width: fieldWidth)
            .frame(maxWidth: fieldWidth == nil ? .infinity : nil)
            field(.reps, placeholder: hint?.reps.map(String.init))
                .frame(width: fieldWidth)
                .frame(maxWidth: fieldWidth == nil ? .infinity : nil)
        case .duration:
            field(.duration, placeholder: hint?.durationSec.map(String.init))
                .frame(width: fieldWidth.map { $0 * 2 + SetTableLayout.spacing })
                .frame(maxWidth: fieldWidth == nil ? .infinity : nil)
        }
    }

    private func field(_ field: SetField, placeholder: String?) -> some View {
        SetInputField(
            field: field,
            text: text[field],
            placeholder: placeholder,
            isError: missingFields.contains(field),
            label: label(for: field),
            onChange: { onTextChange(field, $0) }
        )
        .accessibilityIdentifier("\(identifierPrefix).\(field.identifier)")
    }

    private func label(for field: SetField) -> Text {
        switch field {
        case .weight where type == .bodyweightReps:
            Text("set.field.addedWeight \(number) \(weightUnit.symbol)", bundle: .module)
        case .weight: Text("set.field.weight \(number) \(weightUnit.symbol)", bundle: .module)
        case .reps: Text("set.field.reps \(number)", bundle: .module)
        case .duration: Text("set.field.duration \(number)", bundle: .module)
        }
    }

}

extension SetField {
    /// Erişilebilirlik tanımlayıcısının son parçası.
    fileprivate var identifier: String {
        switch self {
        case .weight: "weight"
        case .reps: "reps"
        case .duration: "duration"
        }
    }
}

/// Seti tamamlar; tamamlanmışsa tamamlamayı geri alır. 44 pt dokunma alanı.
private struct CompleteSetButton: View {
    let completed: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: completed ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(completed ? AnyShapeStyle(Palette.accent) : AnyShapeStyle(.secondary))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            completed ? Text("set.complete.undo", bundle: .module) : Text("set.complete", bundle: .module)
        )
        .accessibilityAddTraits(completed ? .isSelected : [])
    }
}

#if DEBUG
    #Preview("Set table · Light") {
        List {
            SetTableHeader(type: .weightReps)
            SetRow(
                number: 1, type: .weightReps, previous: WorkoutSet(position: 0, weightKg: 80, reps: 8), hint: nil,
                text: SetInputText(WorkoutSet(position: 0, weightKg: 82.5, reps: 8), unit: .kg, locale: .current),
                missingFields: [], completed: true, identifierPrefix: "set.1.0", onTextChange: { _, _ in },
                onToggleComplete: {})
            SetRow(
                number: 2, type: .weightReps, previous: nil, hint: WorkoutSet(position: 1, weightKg: 82.5, reps: 8),
                text: SetInputText(), missingFields: [], completed: false, identifierPrefix: "set.1.1",
                onTextChange: { _, _ in }, onToggleComplete: {})
            SetTableHeader(type: .duration)
            SetRow(
                number: 1, type: .duration, previous: WorkoutSet(position: 0, durationSec: 75), hint: nil,
                text: SetInputText(), missingFields: [.duration], completed: false, identifierPrefix: "set.2.0",
                onTextChange: { _, _ in }, onToggleComplete: {})
        }
    }

    #Preview("Set table · AX3") {
        List {
            SetTableHeader(type: .weightReps)
            SetRow(
                number: 1, type: .weightReps, previous: WorkoutSet(position: 0, weightKg: 80, reps: 8), hint: nil,
                text: SetInputText(WorkoutSet(position: 0, weightKg: 82.5, reps: 8), unit: .kg, locale: .current),
                missingFields: [], completed: true, identifierPrefix: "set.1.0", onTextChange: { _, _ in },
                onToggleComplete: {})
        }
        .dynamicTypeSize(.accessibility3)
    }

    #Preview("Set table · Dark") {
        List {
            SetTableHeader(type: .bodyweightReps)
            SetRow(
                number: 1, type: .bodyweightReps, previous: WorkoutSet(position: 0, weightKg: 10, reps: 12),
                hint: nil, text: SetInputText(), missingFields: [.reps], completed: false,
                identifierPrefix: "set.1.0", onTextChange: { _, _ in }, onToggleComplete: {})
        }
        .environment(\.weightUnit, .lb)
        .preferredColorScheme(.dark)
    }
#endif
