import Foundation

struct UploadService: Sendable {
    private let session = URLSession(configuration: .ephemeral)

    func upload(_ file: URL, using config: SxcuConfig) async throws -> String {
        let body = config.body ?? "None"
        guard body.caseInsensitiveCompare("MultipartFormData") == .orderedSame else {
            throw RequestError.unsupportedBody(body)
        }

        let form = MultipartFormData()
        var request = try SxcuRequest.make(for: config)
        request.setValue(form.contentType, forHTTPHeaderField: "Content-Type")

        let fields = (config.arguments ?? [:]).mapValues {
            $0.replacingOccurrences(of: "{filename}", with: file.lastPathComponent)
        }

        let bodyFile = FileManager.default.temporaryDirectory
            .appending(path: "DropBar-\(UUID().uuidString).upload")
        defer { try? FileManager.default.removeItem(at: bodyFile) }
        try form.write(
            fields: fields,
            fileField: config.fileFormName ?? "file",
            file: file,
            to: bodyFile
        )

        let (data, response) = try await session.upload(for: request, fromFile: bodyFile)
        return try SxcuRequest.result(from: data, response: response, config: config)
    }
}