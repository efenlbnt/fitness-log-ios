import Foundation

/// Kütüphanedeki bir egzersiz.
///
/// Hazır egzersizler İngilizce `name` ve Türkçe `nameTr` taşır. Özel egzersizlerin tek adı vardır
/// (`name`, her dilde gösterilir) ve `nameTr == nil`. Gösterilecek ad için `displayName(for:)` kullanılır.
public struct Exercise: Sendable, Hashable {
    /// Kaydedilene kadar `0`.
    public var id: Int64
    /// Hazır egzersizde İngilizce ad; özel egzersizde kullanıcının girdiği ad.
    public var name: String
    /// Hazır egzersizde Türkçe ad; özel egzersizde `nil`.
    public var nameTr: String?
    public var muscleGroup: MuscleGroup
    public var equipment: Equipment
    public var type: ExerciseType
    /// Kullanıcı oluşturduysa `true`.
    public var isCustom: Bool
    /// Geçmişte kullanılırken "silinen" egzersiz: kütüphanede gizli, geçmiş ve grafikler için saklı.
    public var isArchived: Bool

    public init(
        id: Int64 = 0,
        name: String,
        nameTr: String? = nil,
        muscleGroup: MuscleGroup,
        equipment: Equipment,
        type: ExerciseType,
        isCustom: Bool,
        isArchived: Bool = false
    ) {
        self.id = id
        self.name = name
        self.nameTr = nameTr
        self.muscleGroup = muscleGroup
        self.equipment = equipment
        self.type = type
        self.isCustom = isCustom
        self.isArchived = isArchived
    }

    /// Görünen ad kuralının tek yeri (spec §2): dil Türkçe ise `nameTr ?? name`, diğer dillerde `name`.
    public func displayName(for locale: Locale) -> String {
        locale.language.languageCode == .turkish ? nameTr ?? name : name
    }
}
