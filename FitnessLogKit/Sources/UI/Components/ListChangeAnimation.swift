import SwiftUI

extension View {
    /// Satır eklenip çıkarılınca (`ids` değişince) listeyi varsayılan animasyonla günceller; Reduce Motion açıkken
    /// animasyonsuz. Satırlar veritabanı gözleminden geldiği için değişiklik kendiliğinden animasyonlu değildir.
    func animatesListChanges(_ ids: some Equatable) -> some View {
        modifier(ListChangeAnimation(ids: ids))
    }
}

private struct ListChangeAnimation<IDs: Equatable>: ViewModifier {
    let ids: IDs

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : .default, value: ids)
    }
}
