import Foundation

enum RequestError: Error, Equatable, Sendable {
    case invalidClipboard
    case invalidRequestURL
    case unsupportedBody(String)
    case http(Int)
    case missingValue(String)
    case emptyResponse
    case network(String)
    case file(String)
    case other(String)

    init(_ error: any Error) {
        self = switch error {
            case let error as RequestError: error
            case let error as URLError: .network(error.localizedDescription)
            case let error as CocoaError: .file(error.localizedDescription)
            default: .other(error.localizedDescription)
        }
    }

    var message: String {
        switch self {
            case .invalidClipboard:
                String(localized: "error.invalidClipboard", bundle: L10n.bundle)
            case .invalidRequestURL:
                String(localized: "error.invalidRequestURL", bundle: L10n.bundle)
            case .unsupportedBody(let body):
                String(localized: "error.unsupportedBody \(body)", bundle: L10n.bundle)
            case .missingValue(let path):
                String(localized: "error.missingValue \(path)", bundle: L10n.bundle)
            case .emptyResponse:
                String(localized: "error.emptyResponse", bundle: L10n.bundle)
            case .http(401), .http(403):
                String(localized: "error.unauthorized", bundle: L10n.bundle)
            case .http(413):
                String(localized: "error.tooLarge", bundle: L10n.bundle)
            case .http(let code):
                String(localized: "error.http \(code)", bundle: L10n.bundle)
            case .network(let description):
                String(localized: "error.network \(description)", bundle: L10n.bundle)
            case .file(let description):
                String(localized: "error.file \(description)", bundle: L10n.bundle)
            case .other(let description):
                description
        }
    }
}