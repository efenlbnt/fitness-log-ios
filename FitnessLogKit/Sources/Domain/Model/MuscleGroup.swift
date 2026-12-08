import Foundation

/// Egzersizin hedeflediği ana kas grubu. Kütüphanede gruplama ve filtreleme için kullanılır.
/// `rawValue` saklanan değerdir ve Android'deki enum adıyla birebir aynıdır (spec §3).
public enum MuscleGroup: String, CaseIterable, Sendable {
    case chest = "CHEST"
    case back = "BACK"
    case shoulders = "SHOULDERS"
    case biceps = "BICEPS"
    case triceps = "TRICEPS"
    case forearms = "FOREARMS"
    case core = "CORE"
    case quads = "QUADS"
    case hamstrings = "HAMSTRINGS"
    case glutes = "GLUTES"
    case calves = "CALVES"
    case fullBody = "FULL_BODY"
}
