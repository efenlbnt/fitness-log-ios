import Domain
import SwiftUI

/// Set tablosunun kompakt sayı alanı. Boşken ipucu (`placeholder`) soluk görünür; `isError` alanı kırmızıyla
/// vurgular.
///
/// Metnin sahibi çağırandır (`text`); her geçerli düzenleme `onChange` ile hemen bildirilir. Giriş filtresi
/// (`SetField.accepted(_:previous:)`) alanın kendi durumunda uygulanır: reddedilen düzenlemede alan geçerli metne
/// döner.
/// Filtre çağıranın setter'ında uygulansaydı `TextField` reddedilen metni göstermeye devam ederdi (değer
/// değişmediği için yeniden çizilmez).
struct SetInputField: View {
    let field: SetField
    let text: String
    let placeholder: String?
    let isError: Bool
    let label: Text
    /// Hatalıyken VoiceOver ipucu.
    let errorHint: Text
    let onChange: (String) -> Void

    @State private var draft: String
    @FocusState private var isFocused: Bool

    init(
        field: SetField,
        text: String,
        placeholder: String?,
        isError: Bool,
        label: Text,
        errorHint: Text = Text("set.field.required", bundle: .module),
        onChange: @escaping (String) -> Void
    ) {
        self.field = field
        self.text = text
        self.placeholder = placeholder
        self.isError = isError
        self.label = label
        self.errorHint = errorHint
        self.onChange = onChange
        _draft = State(initialValue: text)
    }

    var body: some View {
        TextField(text: $draft, prompt: Text(verbatim: placeholder ?? "")) { label }
            .multilineTextAlignment(.center)
            .monospacedDigit()
            .numericKeyboard(field)
            .padding(.horizontal, 4)
            .frame(minHeight: 44)
            .background(
                isError ? AnyShapeStyle(.red.opacity(0.12)) : AnyShapeStyle(.fill.tertiary),
                in: .rect(cornerRadius: 8)
            )
            .overlay {
                if isError {
                    RoundedRectangle(cornerRadius: 8).strokeBorder(.red, lineWidth: 1)
                }
            }
            // `TextField`'ın etiket kapanışı erişilebilirlik ağacına geçmiyor (ör. birimli "Set 1 weight in lb").
            .accessibilityLabel(label)
            .accessibilityHint(isError ? errorHint : Text(verbatim: ""))
            .focused($isFocused)
            .toolbar {
                // Sayı klavyesinde "return" yok; her alan kendi öğesini yalnız odaktayken gösterir.
                ToolbarItemGroup(placement: .keyboard) {
                    if isFocused {
                        Spacer()
                        Button {
                            isFocused = false
                        } label: {
                            Text("keyboard.done", bundle: .module)
                        }
                    }
                }
            }
            .onChange(of: draft) { old, new in
                guard new != text else { return }
                let accepted = field.accepted(new, previous: old)
                if accepted != new {
                    draft = accepted  // Bu değişiklik de buraya gelir ve bildirilir.
                } else {
                    onChange(new)
                }
            }
            // Çağıran `text`'i senkron günceller; farklıysa metni çağıran değiştirmiştir (ör. ipucuyla dolması).
            .onChange(of: text) { _, new in if draft != new { draft = new } }
    }
}

extension SetField {
    /// Düzenleme sonrası alanda kalacak metin: geçerliyse `text`; sona ekleme ise (hızlı yazımda birkaç tuş tek
    /// değişiklik olarak gelebilir) `text`'in en uzun geçerli öneki; değilse `previous`.
    func accepted(_ text: String, previous: String) -> String {
        guard !accepts(text) else { return text }
        guard text.hasPrefix(previous) else { return previous }
        var prefix = text
        while prefix.count > previous.count, !accepts(prefix) { prefix.removeLast() }
        return prefix
    }
}

extension View {
    @ViewBuilder
    fileprivate func numericKeyboard(_ field: SetField) -> some View {
        #if os(iOS)
            keyboardType(field == .weight ? .decimalPad : .numberPad)
        #else
            self
        #endif
    }
}

#if DEBUG
    #Preview("Fields · Light") {
        @Previewable @State var text = "82,5"
        HStack {
            SetInputField(
                field: .weight, text: text, placeholder: "80", isError: false, label: Text(verbatim: "Weight"),
                onChange: { text = $0 })
            SetInputField(
                field: .reps, text: "", placeholder: "8", isError: false, label: Text(verbatim: "Reps"),
                onChange: { _ in })
            SetInputField(
                field: .reps, text: "", placeholder: nil, isError: true, label: Text(verbatim: "Reps"),
                onChange: { _ in })
        }
        .frame(width: 240)
        .padding()
    }

    #Preview("Fields · Dark") {
        HStack {
            SetInputField(
                field: .weight, text: "100", placeholder: nil, isError: false, label: Text(verbatim: "Weight"),
                onChange: { _ in })
            SetInputField(
                field: .reps, text: "", placeholder: nil, isError: true, label: Text(verbatim: "Reps"),
                onChange: { _ in })
        }
        .frame(width: 160)
        .padding()
        .preferredColorScheme(.dark)
    }
#endif
