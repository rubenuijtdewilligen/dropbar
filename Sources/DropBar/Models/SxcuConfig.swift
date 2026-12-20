import Foundation

struct SxcuConfig: Codable, Identifiable, Equatable {
    let id: UUID
    var version: String?
    var name: String
    var destinationType: String
    var requestMethod: String
    var requestURL: String
    var headers: [String: String]?
    var urlTemplate: String?
    var body: String?
    var fileFormName: String?
    var data: String?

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
    }

    init(
        id: UUID = UUID(),
        version: String? = nil,
        name: String,
        destinationType: String,
        requestMethod: String = "POST",
        requestURL: String,
        headers: [String: String]? = nil,
        urlTemplate: String? = nil,
        body: String? = nil,
        fileFormName: String? = nil,
        data: String? = nil
    ) {
        self.id = id
        self.version = version
        self.name = name
        self.destinationType = destinationType
        self.requestMethod = requestMethod
        self.requestURL = requestURL
        self.headers = headers
        self.urlTemplate = urlTemplate
        self.body = body
        self.fileFormName = fileFormName
        self.data = data
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = UUID()
        self.version = try container.decodeIfPresent(String.self, forKey: .version)
        self.name = try container.decode(String.self, forKey: .name)
        self.destinationType = try container.decode(String.self, forKey: .destinationType)
        self.requestMethod = try container.decode(String.self, forKey: .requestMethod)
        self.requestURL = try container.decode(String.self, forKey: .requestURL)
        self.headers = try container.decodeIfPresent([String: String].self, forKey: .headers)
        self.urlTemplate = try container.decodeIfPresent(String.self, forKey: .urlTemplate)
        self.body = try container.decodeIfPresent(String.self, forKey: .body)
        self.fileFormName = try container.decodeIfPresent(String.self, forKey: .fileFormName)
        self.data = try container.decodeIfPresent(String.self, forKey: .data)
    }

    var supportsUpload: Bool {
        destinationType.localizedCaseInsensitiveContains("Uploader")
    }

    var supportsURLShortening: Bool {
        destinationType.localizedCaseInsensitiveContains("URLShortener")
    }
}
