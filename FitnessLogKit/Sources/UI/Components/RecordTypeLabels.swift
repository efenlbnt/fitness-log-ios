import Domain
import SwiftUI

// Rekor türlerinin kullanıcıya görünen etiketleri; İlerleme ve rekor kutlaması aynı eşlemeyi kullanır (spec §8).

extension RecordType {
    /// String Catalog anahtarı.
    var titleKey: String { "progress.recordType.\(rawValue)" }

    var title: Text { Text(LocalizedStringKey(titleKey), bundle: .module) }
}
