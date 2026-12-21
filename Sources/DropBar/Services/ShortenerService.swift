import Foundation

struct ShortenerService: Sendable {
    private let session = URLSession(configuration: .ephemeral)

    func shorten(_ link: String, using config: SxcuConfig) async throws -> String {
        let request = try makeRequest(link: link, config: config)
        let (data, response) = try await session.data(for: request)

        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw RequestError.http(http.statusCode)
        }

        var template = config.urlTemplate ?? ""
        if template.isEmpty { template = "{response}" }

        let result = try TemplateEngine.resolve(template, response: data)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !result.isEmpty else { throw RequestError.emptyResponse }
        return result
    }

    func makeRequest(link: String, config: SxcuConfig) throws -> URLRequest {
        let body = config.body ?? "None"
        guard body.caseInsensitiveCompare("JSON") == .orderedSame else {
            throw RequestError.unsupportedBody(body)
        }

        // ShareX allows a request URL without a scheme.
        let address = config.requestURL.contains("://") ? config.requestURL : "https://\(config.requestURL)"
        guard let url = URL(string: address) else { throw RequestError.invalidRequestURL }

        var request = URLRequest(url: url)
        request.httpMethod = config.requestMethod ?? "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (field, value) in config.headers ?? [:] {
            request.setValue(value, forHTTPHeaderField: field)
        }
        request.httpBody = config.data.map {
            Data($0.replacingOccurrences(of: "{input}", with: TemplateEngine.jsonEscaped(link)).utf8)
        }
        return request
    }
}