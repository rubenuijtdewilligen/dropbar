import Foundation
import UniformTypeIdentifiers

struct MultipartFormData: Sendable {
    let boundary = "DropBar-\(UUID().uuidString)"

    var contentType: String { "multipart/form-data; boundary=\(boundary)" }

    func write(fields: [String: String], fileField: String, file: URL, to destination: URL) throws {
        FileManager.default.createFile(
            atPath: destination.path,
            contents: nil,
            attributes: [.posixPermissions: 0o600]
        )
        let output = try FileHandle(forWritingTo: destination)
        defer { try? output.close() }
        let input = try FileHandle(forReadingFrom: file)
        defer { try? input.close() }

        func append(_ text: String) throws {
            try output.write(contentsOf: Data(text.utf8))
        }

        for (name, value) in fields {
            try append("--\(boundary)\r\n")
            try append("Content-Disposition: form-data; name=\"\(escaped(name))\"\r\n\r\n")
            try append("\(value)\r\n")
        }

        let mimeType = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType
            ?? "application/octet-stream"
        try append("--\(boundary)\r\n")
        try append("Content-Disposition: form-data; name=\"\(escaped(fileField))\"; ")
        try append("filename=\"\(escaped(file.lastPathComponent))\"\r\n")
        try append("Content-Type: \(mimeType)\r\n\r\n")

        while let chunk = try input.read(upToCount: 1_048_576), !chunk.isEmpty {
            try output.write(contentsOf: chunk)
        }
        try append("\r\n--\(boundary)--\r\n")
    }

    private func escaped(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\"", with: "%22")
            .replacingOccurrences(of: "\r", with: "%0D")
            .replacingOccurrences(of: "\n", with: "%0A")
    }
}