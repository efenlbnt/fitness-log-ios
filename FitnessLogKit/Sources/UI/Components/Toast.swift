import SwiftUI

extension View {
    /// Ekranın altında birkaç saniye görünen kısa mesaj.
    ///
    /// - Parameters:
    ///   - text: Gösterilecek (yerelleştirilmiş) metin; `nil` = toast yok.
    ///   - id: Mesajın benzersiz kimliği. Kimlik değişince toast yeniden gösterilir ve süresi baştan başlar;
    ///     böylece art arda aynı metin de yeniden görünür.
    ///   - duration: Görünme süresi; `nil` = zamanla kapanmaz (WCAG zaman sınırı: eylemli mesajlar), kapatma
    ///     düğmesi ve aşağı kaydırma ile kapanır.
    ///   - action: Metnin yanında gösterilen isteğe bağlı eylem düğmesi. Basılınca toast'u kapatmaz; çağıran
    ///     mesajı kendisi temizler.
    ///   - onDismiss: Süre dolunca veya kullanıcı kapatınca gösterilen mesajın `id`'siyle çağrılır.
    func toast<ID: Hashable>(
        _ text: String?,
        id: ID?,
        duration: Duration? = .seconds(3),
        action: ToastAction? = nil,
        onDismiss: @escaping (ID) -> Void
    ) -> some View {
        modifier(ToastModifier(text: text, id: id, duration: duration, action: action, onDismiss: onDismiss))
    }
}

/// Toast'taki eylem düğmesi.
struct ToastAction {
    /// Yerelleştirilmiş düğme metni.
    let label: String
    let accessibilityIdentifier: String
    let perform: () -> Void
}

private struct ToastModifier<ID: Hashable>: ViewModifier {
    let text: String?
    let id: ID?
    let duration: Duration?
    let action: ToastAction?
    let onDismiss: (ID) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            ZStack {
                if let text, let id {
                    ToastView(text: text, action: action, onClose: duration == nil ? { onDismiss(id) } : nil)
                        .id(id)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                        .task(id: id) {
                            AccessibilityNotification.Announcement(text).post()
                            guard let duration else { return }
                            try? await Task.sleep(for: duration)
                            guard !Task.isCancelled else { return }
                            onDismiss(id)
                        }
                }
            }
            .animation(.default, value: id)
        }
    }
}

/// Toast'un görünümü: yuvarlak köşeli materyal zeminli, çok satıra sarılabilen metin; isteğe bağlı eylem ve kapatma
/// düğmesi (kapatılabilir toast aşağı kaydırılarak da kapanır).
struct ToastView: View {
    let text: String
    var action: ToastAction?
    var onClose: (() -> Void)?

    var body: some View {
        if action != nil || onClose != nil {
            HStack(spacing: 8) {
                Text(text)
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let action {
                    Button(action: action.perform) {
                        Text(verbatim: action.label)
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                    .tint(Palette.accent)
                    .accessibilityIdentifier(action.accessibilityIdentifier)
                }
                if let onClose {
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("toast.close", bundle: .module))
                    .accessibilityIdentifier("toastClose")
                }
            }
            .modifier(ToastBackground())
            .gesture(
                DragGesture(minimumDistance: 16).onEnded { value in
                    if value.translation.height > 16 { onClose?() }
                }
            )
            // Kapsayıcı öğe: düğmeler kendi tanımlayıcılarını korur.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("toastMessage")
        } else {
            Text(text)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .modifier(ToastBackground())
                .accessibilityIdentifier("toastMessage")
        }
    }
}

private struct ToastBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .background(.regularMaterial, in: .rect(cornerRadius: 16))
            .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
            // Geniş ekranda içerikle aynı okunabilir genişlik (spec §11).
            .frame(maxWidth: 720)
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
    }
}

#if DEBUG
    #Preview("Toast · Light") {
        Color.clear.toast("Exercise archived; it will still appear in your past workouts", id: 1) { _ in }
    }

    #Preview("Toast · Dark") {
        Color.clear.toast("Exercise deleted", id: 1) { _ in }
            .preferredColorScheme(.dark)
    }

    #Preview("Toast · Action · Light") {
        Color.clear.toast(
            "Workout saved", id: 1, duration: nil,
            action: ToastAction(label: "Save as routine", accessibilityIdentifier: "action", perform: {})
        ) { _ in }
    }

    #Preview("Toast · Action · Dark") {
        Color.clear.toast(
            "Antrenman kaydedildi", id: 1, duration: nil,
            action: ToastAction(label: "Rutin olarak kaydet", accessibilityIdentifier: "action", perform: {})
        ) { _ in }
        .preferredColorScheme(.dark)
    }
#endif
