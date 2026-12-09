import SwiftUI

extension View {
    /// iOS'ta başlığı satır içi gösterir; `swift test`'in derlendiği macOS'ta yok sayılır.
    func navigationBarTitleDisplayModeInline() -> some View {
        #if os(iOS)
            navigationBarTitleDisplayMode(.inline)
        #else
            self
        #endif
    }
}
