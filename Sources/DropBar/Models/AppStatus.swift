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
    case shortening
    case uploading(String)
    case failed(RequestError)
    case screenPermissionNeeded
    case captureCancelled
    case imageCopied
    case recording, savingRecording, recordingSaved
    case convertingToGIF
    case alreadyImported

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
            case .shortening:
                String(localized: "status.shortening", bundle: L10n.bundle)
            case .uploading(let file):
                String(localized: "status.uploading \(file)", bundle: L10n.bundle)
            case .failed(let error):
                error.message
            case .screenPermissionNeeded:
                String(localized: "status.screenPermission", bundle: L10n.bundle)
            case .captureCancelled:
                String(localized: "status.captureCancelled", bundle: L10n.bundle)
            case .imageCopied:
                String(localized: "status.imageCopied", bundle: L10n.bundle)
            case .recording:
                String(localized: "status.recording", bundle: L10n.bundle)
            case .savingRecording:
                String(localized: "status.savingRecording", bundle: L10n.bundle)
            case .recordingSaved:
                String(localized: "status.recordingSaved", bundle: L10n.bundle)
            case .convertingToGIF:
                String(localized: "status.convertingToGIF", bundle: L10n.bundle)
            case .alreadyImported:
                String(localized: "status.alreadyImported", bundle: L10n.bundle)
        }
    }
}