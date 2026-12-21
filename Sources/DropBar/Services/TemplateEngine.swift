import Foundation

enum TemplateEngine {
    /// Escapes a value so it can be placed inside a JSON string.
    static func jsonEscaped(_ value: String) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        guard let data = try? encoder.encode(value) else { return value }
        return String(String(decoding: data, as: UTF8.self).dropFirst().dropLast())
    }

    /// Fills in `{json:path}` and `{response}` in a single pass.
    static func resolve(_ template: String, response: Data) throws -> String {
        let pattern = #/\{json:([^{}]+)\}|\{response\}/#
        var result = ""
        var end = template.startIndex

        for match in template.matches(of: pattern) {
            result += template[end..<match.range.lowerBound]
            if let path = match.output.1 {
                result += try jsonValue(at: String(path), in: response)
            } else {
                result += String(decoding: response, as: UTF8.self)
            }
            end = match.range.upperBound
        }
        return result + template[end...]
    }

    /// Supports paths such as `url`, `files[0].url` and `[0].url`.
    private static func jsonValue(at path: String, in data: Data) throws -> String {
        let missing = RequestError.missingValue(path)
        guard var current = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
        else { throw missing }

        for key in path.drop(while: { $0 == "$" }).split(whereSeparator: { ".[]".contains($0) }) {
            if let object = current as? [String: Any], let next = object[String(key)] {
                current = next
            } else if let array = current as? [Any], let index = Int(key), array.indices.contains(index) {
                current = array[index]
            } else {
                throw missing
            }
        }

        if let string = current as? String { return string }
        if let number = current as? NSNumber { return number.stringValue }
        throw missing
    }
}