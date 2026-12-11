import SwiftUI

extension View {
    /// Geniş ekranda (iPad, yatay iPhone) kaydırılan içeriği en fazla 720 pt genişlikte ve ortalı tutar (spec §11).
    /// Kaydırma alanı ve zemin tam genişlikte kalır; yalnız yatay güvenli alan büyür, liste kendi kenar boşluklarını
    /// bunun içinde uygular. Dar ekranda ek boşluk 0'dır (düzen değişmez). Ekranın kök `List`/`Form`/`ScrollView`'ına
    /// uygulanır.
    func readableContentWidth() -> some View {
        modifier(ReadableContentWidth())
    }
}

private struct ReadableContentWidth: ViewModifier {
    private static let maxWidth: CGFloat = 720

    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .safeAreaPadding(.horizontal, max(0, (width - Self.maxWidth) / 2))
            .onGeometryChange(for: CGFloat.self) {
                $0.size.width
            } action: {
                width = $0
            }
    }
}
