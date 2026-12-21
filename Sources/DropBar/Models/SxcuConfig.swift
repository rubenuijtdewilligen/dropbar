import Foundation

struct SxcuConfig: Codable, Equatable, Sendable {
    var version: String?
    var name: String?
    var destinationType: String?
    var requestMethod: String?
    var requestURL: String
    var headers: [String: String]?
    var urlTemplate: String?
    var body: String?
    var fileFormName: String?
    var data: String?
    var arguments: [String: String]?

    enum CodingKeys: String, CodingKey {
        case version = "Version"
        case name = "Name"
        case destinationType = "DestinationType"
        case requestMethod = "RequestMethod"
        case requestURL = "RequestURL"
        case headers = "Headers"
        case urlTemplate = "URL"
        case body = "Body"
        case fileFormName = "FileFormName"
        case data = "Data"
        case arguments = "Arguments"
    }

    var displayName: String {
        if let name, !name.isEmpty { return name }
        return URL(string: requestURL)?.host() ?? requestURL
    }

    var supportsUpload: Bool {
        destinationType?.localizedCaseInsensitiveContains("Uploader") ?? false
    }

    var supportsURLShortening: Bool {
        destinationType?.localizedCaseInsensitiveContains("URLShortener") ?? false
    }
}

struct StoredConfig: Identifiable, Equatable, Sendable {
    let id: UUID
    let config: SxcuConfig
}