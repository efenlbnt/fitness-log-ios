import SwiftUI

/// Alt bardaki sekmeler, spec §1'deki sırayla.
public enum AppTab: String, CaseIterable, Hashable, Sendable {
    case workout
    case exercises
    case history
    case progress
    case settings

    /// String Catalog anahtarı; sekme etiketi ve gezinme başlığı olarak kullanılır.
    var titleKey: String { "tab.\(rawValue)" }

    var systemImage: String {
        switch self {
        case .workout: "figure.strengthtraining.traditional"
        case .exercises: "dumbbell.fill"
        case .history: "calendar"
        case .progress: "chart.line.uptrend.xyaxis"
        case .settings: "gearshape"
        }
    }

    /// UI testlerinin sekme düğmesini bulduğu kimlik.
    var accessibilityIdentifier: String { "tab.\(rawValue)" }

    var title: Text { Text(LocalizedStringKey(titleKey), bundle: .module) }
}
