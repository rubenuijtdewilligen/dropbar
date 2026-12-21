import Foundation

struct ShortenerService: Sendable {
    private let session = URLSession(configuration: .ephemeral)

    func shorten(_ link: String, using config: SxcuConfig) async throws -> String {
        let request = try makeRequest(link: link, config: config)
        let (data, response) = try await session.data(for: request)
        return try SxcuRequest.result(from: data, response: response, config: config)
    }

    func makeRequest(link: String, config: SxcuConfig) throws -> URLRequest {
        let body = config.body ?? "None"
        guard body.caseInsensitiveCompare("JSON") == .orderedSame else {
            throw RequestError.unsupportedBody(body)
        }

        var request = try SxcuRequest.make(for: config)
        if request.value(forHTTPHeaderField: "Content-Type") == nil {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        request.httpBody = config.data.map {
            Data($0.replacingOccurrences(of: "{input}", with: TemplateEngine.jsonEscaped(link)).utf8)
        }
        return request
    }
}