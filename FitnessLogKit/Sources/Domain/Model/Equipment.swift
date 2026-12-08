import Foundation

/// Egzersizin yapıldığı ekipman. `rawValue` Android'deki enum adıyla birebir aynıdır (spec §3).
public enum Equipment: String, CaseIterable, Sendable {
    case barbell = "BARBELL"
    case dumbbell = "DUMBBELL"
    case kettlebell = "KETTLEBELL"
    case machine = "MACHINE"
    case cable = "CABLE"
    case bodyweight = "BODYWEIGHT"
    case resistanceBand = "RESISTANCE_BAND"
    case other = "OTHER"
}
