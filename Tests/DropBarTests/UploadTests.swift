import Foundation
import Testing
@testable import DropBar

@Test func buildsMultipartBody() throws {
    let directory = FileManager.default.temporaryDirectory
    let source = directory.appending(path: "\(UUID().uuidString).txt")
    let output = directory.appending(path: UUID().uuidString)
    defer {
        try? FileManager.default.removeItem(at: source)
        try? FileManager.default.removeItem(at: output)
    }
    try Data("hello".utf8).write(to: source)

    let form = MultipartFormData()
    try form.write(fields: ["a": "b"], fileField: "file", file: source, to: output)
    let body = try String(contentsOf: output, encoding: .utf8)

    #expect(body.contains("name=\"a\"\r\n\r\nb\r\n"))
    #expect(body.contains("name=\"file\"; filename=\"\(source.lastPathComponent)\""))
    #expect(body.contains("Content-Type: text/plain\r\n\r\nhello\r\n"))
    #expect(body.hasSuffix("--\(form.boundary)--\r\n"))
}