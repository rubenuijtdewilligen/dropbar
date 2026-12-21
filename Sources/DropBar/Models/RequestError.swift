import Foundation

enum RequestError: Error, Equatable, Sendable {
    case invalidClipboard
    case invalidRequestURL
    case unsupportedBody(String)
    case http(Int)
    case missingValue(String)
    case emptyResponse
    case network(String)

    var message: String {
        switch self {
        case .invalidClipboard:
            String(localized: "error.invalidClipboard", bundle: L10n.bundle)
        case .invalidRequestURL:
            String(localized: "error.invalidRequestURL", bundle: L10n.bundle)
        case .unsupportedBody(let body):
            String(localized: "error.unsupportedBody \(body)", bundle: L10n.bundle)
        case .http(let code):
            String(localized: "error.http \(code)", bundle: L10n.bundle)
        case .missingValue(let path):
            String(localized: "error.missingValue \(path)", bundle: L10n.bundle)
        case .emptyResponse:
            String(localized: "error.emptyResponse", bundle: L10n.bundle)
        case .network(let description):
            description
        }
    }
}