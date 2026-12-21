import Foundation

enum AppStatus: Equatable, Sendable {
    case ready
    case pickingColor
    case copied(String)
    case colorCancelled

    var message: String {
        switch self {
        case .ready:
            String(localized: "status.ready", bundle: L10n.bundle)
        case .pickingColor:
            String(localized: "status.pickingColor", bundle: L10n.bundle)
        case .copied(let value):
            String(localized: "status.copied \(value)", bundle: L10n.bundle)
        case .colorCancelled:
            String(localized: "status.colorCancelled", bundle: L10n.bundle)
        }
    }
}