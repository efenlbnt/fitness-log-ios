import SwiftUI

extension View {
    /// Ekranın altında birkaç saniye görünen kısa mesaj.
    ///
    /// - Parameters:
    ///   - text: Gösterilecek (yerelleştirilmiş) metin; `nil` = toast yok.
    ///   - id: Mesajın benzersiz kimliği. Kimlik değişince toast yeniden gösterilir ve süresi baştan başlar;
    ///     böylece art arda aynı metin de yeniden görünür.
    ///   - duration: Görünme süresi.
    ///   - onDismiss: Süre dolunca gösterilen mesajın `id`'siyle çağrılır.
    func toast<ID: Hashable>(
        _ text: String?,
        id: ID?,
        duration: Duration = .seconds(3),
        onDismiss: @escaping (ID) -> Void
    ) -> some View {
        modifier(ToastModifier(text: text, id: id, duration: duration, onDismiss: onDismiss))
    }
}

private struct ToastModifier<ID: Hashable>: ViewModifier {
    let text: String?
    let id: ID?
    let duration: Duration
    let onDismiss: (ID) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            ZStack {
                if let text, let id {
                    ToastView(text: text)
                        .id(id)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                        .task(id: id) {
                            AccessibilityNotification.Announcement(text).post()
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

/// Toast'un görünümü: yuvarlak köşeli materyal zeminli, çok satıra sarılabilen metin.
struct ToastView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .background(.regularMaterial, in: .rect(cornerRadius: 16))
            .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            .accessibilityIdentifier("toastMessage")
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
#endif
