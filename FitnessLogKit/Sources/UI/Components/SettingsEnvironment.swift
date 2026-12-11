import Domain
import SwiftUI

extension EnvironmentValues {
    /// Ağırlıkların gösterildiği ve girildiği birim (spec §10); kökte (`RootView`) ayarlardan verilir, preview'larda
    /// kg. Saklanan değer her zaman kg'dır.
    @Entry var weightUnit: WeightUnit = .kg
    /// Egzersizin kendi dinlenmesi yokken kullanılan dinlenme, saniye (ayar); kökte ayarlardan verilir. Rutin
    /// editöründe dinlenme alanının yer tutucusudur.
    @Entry var defaultRestSec: Int = RestTimerState.defaultRestSec
}

extension WeightUnit {
    /// Birim etiketi ("kg", "lb"), String Catalog'dan.
    var symbol: String {
        switch self {
        case .kg: localized("weightUnit.kg")
        case .lb: localized("weightUnit.lb")
        }
    }
}
