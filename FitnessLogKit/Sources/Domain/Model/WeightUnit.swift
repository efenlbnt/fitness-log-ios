/// Ağırlığın gösterildiği ve girildiği birim (spec §10). Ağırlık her zaman kg saklanır; dönüşümü yalnızca UI yapar.
public enum WeightUnit: String, Sendable, Hashable, CaseIterable {
    case kg
    case lb

    /// Uluslararası libre tanımı gereği tam değer.
    public static let kgPerLb = 0.45359237

    /// `kg` bu birimde, yuvarlanmadan.
    public func fromKg(_ kg: Double) -> Double {
        switch self {
        case .kg: kg
        case .lb: kg / Self.kgPerLb
        }
    }

    /// Bu birimdeki `value` kg olarak, yuvarlanmadan.
    public func toKg(_ value: Double) -> Double {
        switch self {
        case .kg: value
        case .lb: value * Self.kgPerLb
        }
    }
}
