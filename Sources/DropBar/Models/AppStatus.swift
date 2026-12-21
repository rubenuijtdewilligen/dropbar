import Foundation

enum AppStatus: Equatable, Sendable {
    case ready
    case pickingColor
    case copied(String)
    case colorCancelled

    case imported(Int)
    case importFailed(String)
    case removed(String)
    case removeFailed(String)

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
        
        case .imported(let count):
            String(localized: "status.imported \(count)", bundle: L10n.bundle)
        case .importFailed(let file):
            String(localized: "status.importFailed \(file)", bundle: L10n.bundle)
        case .removed(let name):
            String(localized: "status.removed \(name)", bundle: L10n.bundle)
        case .removeFailed(let name):
            String(localized: "status.removeFailed \(name)", bundle: L10n.bundle)
        }
    }
}