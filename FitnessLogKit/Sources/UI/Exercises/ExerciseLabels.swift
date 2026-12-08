import Domain
import SwiftUI

// Domain enum'larının kullanıcıya görünen etiketleri; eşlemenin tek yeri.

extension MuscleGroup {
    /// String Catalog anahtarı.
    var titleKey: String { "muscleGroup.\(rawValue)" }

    var title: Text { Text(LocalizedStringKey(titleKey), bundle: .module) }
}

extension Equipment {
    /// String Catalog anahtarı.
    var titleKey: String { "equipment.\(rawValue)" }

    var title: Text { Text(LocalizedStringKey(titleKey), bundle: .module) }
}

extension ExerciseType {
    /// String Catalog anahtarı.
    var titleKey: String { "exerciseType.\(rawValue)" }

    var title: Text { Text(LocalizedStringKey(titleKey), bundle: .module) }
}
