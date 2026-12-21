import Foundation

enum SxcuRequest {
    static func make(for config: SxcuConfig) throws -> URLRequest {
        // ShareX allows a request URL without a scheme.
        let address = config.requestURL.contains("://") ? config.requestURL : "https://\(config.requestURL)"
        guard let url = URL(string: address) else { throw RequestError.invalidRequestURL }

        var request = URLRequest(url: url)
        request.httpMethod = config.requestMethod ?? "POST"
        for (field, value) in config.headers ?? [:] {
            request.setValue(value, forHTTPHeaderField: field)
        }
        return request
    }

    static func result(from data: Data, response: URLResponse, config: SxcuConfig) throws -> String {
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
}