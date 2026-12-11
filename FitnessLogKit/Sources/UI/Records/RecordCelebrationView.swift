import Domain
import SwiftUI

extension View {
    /// Antrenman bitince kırılan rekorların sheet'i (spec §8). Kapatılınca (düğme veya kaydırma) `onDismiss`
    /// çağrılır; "Antrenman kaydedildi" mesajı ondan sonra gelir. Konfeti Hareketi Azalt kapalıyken oynar.
    func recordCelebrationSheet(_ celebration: RecordCelebration?, onDismiss: @escaping () -> Void) -> some View {
        sheet(item: Binding(get: { celebration }, set: { if $0 == nil { onDismiss() } })) { celebration in
            RecordCelebrationSheet(celebration: celebration, onClose: onDismiss)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                // iOS 26 cam sheet yarı saydam; arkadaki düğmeler sızmasın diye opak zemin.
                .presentationBackground(Palette.background)
        }
    }
}

/// Hareketi Azalt ayarını okuyup içeriğe konfeti kararını veren ince sarmalayıcı.
private struct RecordCelebrationSheet: View {
    let celebration: RecordCelebration
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RecordCelebrationView(
            celebration: celebration,
            showsConfetti: !reduceMotion,
            onClose: onClose
        )
    }
}

/// "Yeni kişisel rekor!" başlığı, kırılan her rekor için bir rozet ve kapatma düğmesi; isteğe bağlı konfeti.
struct RecordCelebrationView: View {
    let celebration: RecordCelebration
    let showsConfetti: Bool
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "trophy.fill")
                .font(.largeTitle)
                .foregroundStyle(Palette.accent)
                .accessibilityHidden(true)
            Text("record.celebration.title", bundle: .module)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(celebration.badges) { RecordBadge(badge: $0) }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            Button(action: onClose) {
                Text("record.celebration.close", bundle: .module)
                    .frame(maxWidth: .infinity)
                    // Varsayılan beyaz yazı koyu moddaki açık vurgu zemininde okunmuyor.
                    .foregroundStyle(Palette.onAccent)
            }
            .buttonStyle(.borderedProminent)
            // Büyük kontrol boyutu sistem düğmesini en az 44 pt yüksekliğe getirir.
            .controlSize(.large)
            .tint(Palette.accent)
            .accessibilityIdentifier("recordCelebration.close")
        }
        .frame(maxWidth: 720)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay {
            if showsConfetti {
                ConfettiView()
                    .ignoresSafeArea()
                    .accessibilityIdentifier("recordCelebration.confetti")
            }
        }
        // Kapsayıcı öğe: rozetler ve düğme kendi tanımlayıcılarını korur.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("recordCelebration")
    }
}

/// Egzersiz adı, "Tahmini 1RM · 105 kg" ve "Önceki: 102,5 kg"; VoiceOver tek öğe olarak okur.
private struct RecordBadge: View {
    let badge: RecordBadgeUi

    @Environment(\.locale) private var locale
    @Environment(\.weightUnit) private var weightUnit

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: "star.fill")
                .foregroundStyle(Palette.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: badge.exerciseName)
                    .font(.headline)
                Text(
                    "record.badge.value \(badge.type.title) \(value(badge.valueKg)) \(weightUnit.symbol)",
                    bundle: .module
                )
                .font(.subheadline)
                Text("record.badge.previous \(value(badge.previousKg)) \(weightUnit.symbol)", bundle: .module)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.fill.tertiary, in: .rect(cornerRadius: 12))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("recordCelebration.badge")
    }

    /// Seçili birimde, türünün biçimiyle.
    private func value(_ valueKg: Double) -> String {
        DisplayNumberFormat.recordValue(weightUnit.fromKg(valueKg), type: badge.type, locale: locale)
    }
}

#if DEBUG
    private let previewCelebration = RecordCelebration(
        workoutId: 1,
        records: [
            previewRecord("Bench Press", .heaviestWeight, 90, 87.5),
            previewRecord("Bench Press", .estimatedOneRepMax, 105, 102.5),
            previewRecord("Bench Press", .workoutVolume, 2_250, 2_100),
            previewRecord("Squat", .estimatedOneRepMax, 140, 135),
        ],
        locale: Locale(identifier: "en_US")
    )

    private func previewRecord(_ name: String, _ type: RecordType, _ valueKg: Double, _ previousKg: Double)
        -> NewRecord
    {
        NewRecord(
            exercise: Exercise(
                name: name, muscleGroup: .chest, equipment: .barbell, type: .weightReps, isCustom: false),
            type: type, valueKg: valueKg, previousKg: previousKg)
    }

    #Preview("Celebration · Light") {
        if let previewCelebration {
            RecordCelebrationView(celebration: previewCelebration, showsConfetti: true, onClose: {})
        }
    }

    #Preview("Celebration · Dark") {
        if let previewCelebration {
            RecordCelebrationView(celebration: previewCelebration, showsConfetti: true, onClose: {})
                .environment(\.weightUnit, .lb)
                .preferredColorScheme(.dark)
        }
    }
#endif
