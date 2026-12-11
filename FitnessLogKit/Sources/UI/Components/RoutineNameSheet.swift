import Domain
import SwiftUI

/// Rutin adı alanı (`Form`/`List` bölümü): metin alanı, altında ad hatası ve kırpılmış uzunluk sayacı. Rutin
/// editöründe ve "Rutin olarak kaydet" sheet'inde kullanılır. Ad kaydederken doğrulanır (giriş filtresi yok).
struct RoutineNameSection: View {
    @Binding var name: String
    let error: RoutineNameError?
    /// Alanın tanımlayıcısı; hata metni `"<identifier>Error"` alır.
    let identifier: String
    var onSubmit: () -> Void = {}

    var body: some View {
        Section {
            TextField(text: $name) {
                Text("routineName.label", bundle: .module)
            }
            .submitLabel(.done)
            .onSubmit(onSubmit)
            .accessibilityIdentifier(identifier)
        } footer: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let error {
                    error.text
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("\(identifier)Error")
                }
                Spacer(minLength: 0)
                counter
            }
        }
    }

    /// Kırpılmış ad uzunluğu; sınır aşılınca kırmızı.
    private var counter: some View {
        let length = name.trimmingCharacters(in: .whitespacesAndNewlines).count
        let max = RoutineLimits.nameMaxLength
        return Text(verbatim: "\(length)/\(max)")
            .monospacedDigit()
            .foregroundStyle(length > max ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
            .accessibilityLabel(Text("text.counter \(length) \(max)", bundle: .module))
    }
}

extension RoutineNameError {
    fileprivate var text: Text {
        switch self {
        case .empty: Text("routineName.error.empty", bundle: .module)
        case .tooLong: Text("routineName.error.tooLong \(RoutineLimits.nameMaxLength)", bundle: .module)
        }
    }
}

extension View {
    /// "Rutin olarak kaydet" ad sheet'i (tek bileşen: antrenman bitince ve Geçmiş detayında kullanılır). Ad metninin
    /// sahibi çağıranın ViewModel'idir; "Kaydet" doğrulamayı çağırana bırakır, hata varsa sheet açık kalır.
    ///
    /// - Parameters:
    ///   - isPresented: Sheet açık mı; kapatmak (kaydırma dahil) `onCancel`'ı çağırır.
    ///   - name: Ad alanının metni.
    ///   - error: Son kaydetme denemesinin ad hatası.
    func routineNameSheet(
        isPresented: Bool,
        name: Binding<String>,
        error: RoutineNameError?,
        onSave: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) -> some View {
        sheet(isPresented: Binding(get: { isPresented }, set: { if !$0 { onCancel() } })) {
            RoutineNameSheet(name: name, error: error, onSave: onSave, onCancel: onCancel)
                .presentationDetents([.medium])
        }
    }
}

/// `routineNameSheet` içeriği.
struct RoutineNameSheet: View {
    @Binding var name: String
    let error: RoutineNameError?
    let onSave: () -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                RoutineNameSection(name: $name, error: error, identifier: "routineNameSheet.name", onSubmit: onSave)
            }
            .readableContentWidth()
            .navigationTitle(Text("routineName.sheet.title", bundle: .module))
            .navigationBarTitleDisplayModeInline()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: onCancel) {
                        Text("routineName.sheet.cancel", bundle: .module)
                    }
                    .accessibilityIdentifier("routineNameSheet.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: onSave) {
                        Text("routineName.sheet.save", bundle: .module)
                    }
                    .accessibilityIdentifier("routineNameSheet.save")
                }
            }
        }
    }
}

#if DEBUG
    #Preview("Name sheet · Light") {
        @Previewable @State var name = "Push Day"
        RoutineNameSheet(name: $name, error: nil, onSave: {}, onCancel: {})
    }

    #Preview("Name sheet · Error · Dark") {
        @Previewable @State var name = ""
        RoutineNameSheet(name: $name, error: .empty, onSave: {}, onCancel: {})
            .preferredColorScheme(.dark)
    }
#endif
