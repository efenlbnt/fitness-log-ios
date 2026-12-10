import SwiftUI

/// Başlat ekranındaki rutin kartı (liste satırı): ad, egzersiz özeti (ör. "Bench Press, Squat +2") ve egzersiz
/// sayısı; dokununca düzenler, "Başlat" düğmesi rutinden antrenman başlatır.
struct RoutineCard: View {
    let routine: RoutineSummaryUi
    let isStartDisabled: Bool
    let onStart: () -> Void
    let onEdit: () -> Void

    /// Özette adıyla yazılan egzersiz sayısı; kalanı "+N".
    private static let summaryNameCount = 2

    var body: some View {
        HStack(spacing: 16) {
            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: routine.name)
                        .font(.headline)
                        .lineLimit(1)
                    if !routine.exerciseNames.isEmpty {
                        Text(verbatim: summary)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Text("routineCard.exerciseCount \(routine.exerciseNames.count)", bundle: .module)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text("routineCard.edit.hint", bundle: .module))
            .accessibilityIdentifier("routineCard")

            Button(action: onStart) {
                Text("routineCard.start", bundle: .module)
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.borderedProminent)
            // Büyük kontrol boyutu sistem düğmesini en az 44 pt yüksekliğe getirir.
            .controlSize(.large)
            .tint(Palette.accent)
            // Varsayılan beyaz yazı koyu moddaki açık vurgu zemininde okunmuyor.
            .foregroundStyle(Palette.onAccent)
            .disabled(isStartDisabled)
            .accessibilityLabel(Text("routineCard.start.a11y \(routine.name)", bundle: .module))
            .accessibilityIdentifier("startRoutine")
        }
        .padding(.vertical, 8)
    }

    private var summary: String {
        let shown = routine.exerciseNames.prefix(Self.summaryNameCount).joined(separator: ", ")
        let hidden = routine.exerciseNames.count - Self.summaryNameCount
        return hidden > 0 ? "\(shown) +\(hidden)" : shown
    }
}

#if DEBUG
    private let previewRoutine = RoutineSummaryUi(
        id: 1, name: "Push Day",
        exerciseNames: ["Bench Press", "Overhead Press", "Incline Dumbbell Press", "Triceps Pushdown"])

    #Preview("Card · Light") {
        List { RoutineCard(routine: previewRoutine, isStartDisabled: false, onStart: {}, onEdit: {}) }
    }

    #Preview("Card · Dark") {
        List { RoutineCard(routine: previewRoutine, isStartDisabled: false, onStart: {}, onEdit: {}) }
            .preferredColorScheme(.dark)
    }
#endif
