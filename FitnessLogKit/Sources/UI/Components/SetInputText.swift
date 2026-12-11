import Domain
import Foundation

/// Bir set satırının alanlarındaki metin, yazıldığı gibi (ör. ayrıştırılamayan ara hal "82,"). Metnin sahibi
/// ViewModel'dir ve senkron tutulur; asenkron bir akıştan geri beslenmez (spec §11).
struct SetInputText: Equatable {
    var weight = ""
    var reps = ""
    var duration = ""

    init() {}

    /// Kayıtlı değerlerin alanlarda gösterilecek metni; ağırlık `unit` biriminde. Süre saniye olarak yazılır
    /// ("1:30" değil): sayı klavyesinde ":" yok ve "1:30"u düzenlemek onu bozardı.
    init(_ set: WorkoutSet, unit: WeightUnit, locale: Locale) {
        weight = set.weightKg.map { SetInputFormat.formatWeight($0, unit: unit, locale: locale) } ?? ""
        reps = set.reps.map(String.init) ?? ""
        duration = set.durationSec.map(String.init) ?? ""
    }

    /// Metni boş olmayan ama bir değere ayrıştırılamayan alanlar (ör. tekrar "0").
    var unparsableFields: Set<SetField> {
        var fields: Set<SetField> = []
        if !weight.isEmpty, SetInputFormat.parseWeight(weight) == nil { fields.insert(.weight) }
        if !reps.isEmpty, SetInputFormat.parseReps(reps) == nil { fields.insert(.reps) }
        if !duration.isEmpty, SetInputFormat.parseDurationSec(duration) == nil { fields.insert(.duration) }
        return fields
    }

    subscript(field: SetField) -> String {
        get {
            switch field {
            case .weight: weight
            case .reps: reps
            case .duration: duration
            }
        }
        set {
            switch field {
            case .weight: weight = newValue
            case .reps: reps = newValue
            case .duration: duration = newValue
            }
        }
    }
}

extension SetField {
    /// Alanın yazım sırasında kabul ettiği metin; reddedilen girdi alana hiç yazılmaz. Ağırlık: `,`/`.` ve en
    /// fazla 2 ondalık; tekrar: rakamlar; süre: saniye veya yazılmakta olan "m:ss".
    func accepts(_ text: String) -> Bool {
        switch self {
        case .weight: text.isEmpty || SetInputFormat.parseWeight(text) != nil
        case .reps: text.wholeMatch(of: /[0-9]*/) != nil
        case .duration: text.wholeMatch(of: /[0-9]*(:[0-9]{0,2})?/) != nil
        }
    }
}

extension WorkoutSet {
    /// `field` alanına yazılan `text`'in ayrıştırılmış değeriyle set (ağırlık `unit` biriminde yazılmış, kg
    /// saklanır); ayrıştırılamayan metin değeri `nil` yapar.
    func with(_ field: SetField, parsedFrom text: String, unit: WeightUnit) -> WorkoutSet {
        var set = self
        switch field {
        case .weight: set.weightKg = SetInputFormat.parseWeightKg(text, unit: unit)
        case .reps: set.reps = SetInputFormat.parseReps(text)
        case .duration: set.durationSec = SetInputFormat.parseDurationSec(text)
        }
        return set
    }
}
