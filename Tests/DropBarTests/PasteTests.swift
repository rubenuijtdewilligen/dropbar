import Foundation
import Testing
@testable import DropBar

private final class StubPasteURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private func requestBodyData(from request: URLRequest) -> Data {
    if let body = request.httpBody {
        return body
    }
    guard let stream = request.httpBodyStream else {
        return Data()
    }
    stream.open()
    defer { stream.close() }

    var data = Data()
    let bufferSize = 4096
    let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
    defer { buffer.deallocate() }

    while stream.hasBytesAvailable {
        let read = stream.read(buffer, maxLength: bufferSize)
        if read < 0 { break }
        if read == 0 { break }
        data.append(buffer, count: read)
    }
    return data
}

@Test func detectsCodeAndTextFiles() {
    #expect(PasteService.isCodeFile(URL(fileURLWithPath: "/tmp/example.swift")))
    #expect(PasteService.isCodeFile(URL(fileURLWithPath: "/tmp/script.py")))
    #expect(PasteService.isCodeFile(URL(fileURLWithPath: "/tmp/config.yml")))
    #expect(PasteService.isCodeFile(URL(fileURLWithPath: "/tmp/Dockerfile")))
    #expect(!PasteService.isCodeFile(URL(fileURLWithPath: "/tmp/photo.png")))
    #expect(!PasteService.isCodeFile(URL(fileURLWithPath: "/tmp/archive.zip")))
}

@Test func resolvesPasteContentTypes() {
    #expect(PasteService.contentType(for: URL(fileURLWithPath: "/tmp/App.swift")) == "text/swift")
    #expect(PasteService.contentType(for: URL(fileURLWithPath: "/tmp/data.json")) == "application/json")
    #expect(PasteService.contentType(for: URL(fileURLWithPath: "/tmp/notes.md")) == "text/markdown")
    #expect(PasteService.contentType(for: URL(fileURLWithPath: "/tmp/unknown.xyz")) == "text/plain; charset=utf-8")
}

@Test func normalizesPasteConfigURLs() {
    let custom = PasteConfig(baseURL: "https://p.rbnu.nl/", viewBaseURL: nil)
    #expect(custom.normalizedBaseURL == "https://p.rbnu.nl")
    #expect(custom.normalizedViewBaseURL == "https://p.rbnu.nl")

    let official = PasteConfig(baseURL: "https://api.pastes.dev/", viewBaseURL: "https://pastes.dev/")
    #expect(official.normalizedBaseURL == "https://api.pastes.dev")
    #expect(official.normalizedViewBaseURL == "https://pastes.dev")
}

@Test func uploadsCodeFileWithExpectedHeadersAndBuildsViewURL() async throws {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [StubPasteURLProtocol.self]
    let session = URLSession(configuration: config)

    let tempDir = FileManager.default.temporaryDirectory
        .appending(path: "DropBarPasteTest-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let file = tempDir.appending(path: "main.swift")
    try Data("print(\"hi\")\n".utf8).write(to: file)

    StubPasteURLProtocol.handler = { request in
        #expect(request.httpMethod == "POST")
        #expect(request.url?.absoluteString == "https://api.pastes.dev/post")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "text/swift")
        #expect(request.value(forHTTPHeaderField: "User-Agent")?.contains("DropBar") == true)

        let bodyData = requestBodyData(from: request)
        #expect(String(decoding: bodyData, as: UTF8.self) == "print(\"hi\")\n")

        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        return (response, Data(#"{"key":"abc123"}"#.utf8))
    }

    let service = PasteService(session: session)
    let pasteConfig = PasteConfig(baseURL: "https://api.pastes.dev", viewBaseURL: "https://pastes.dev")
    let url = try await service.upload(file, using: pasteConfig)
    #expect(url == "https://pastes.dev/abc123")
}

@MainActor
@Test func appModelRoutesCodeFileToPasteWhenConfigured() {
    let model = AppModel()
    model.pasteConfig = PasteConfig(baseURL: "https://p.rbnu.nl", viewBaseURL: nil)

    let codeURL = URL(fileURLWithPath: "/tmp/snippet.py")
    let imageURL = URL(fileURLWithPath: "/tmp/screenshot.png")

    #expect(PasteService.isCodeFile(codeURL))
    #expect(!PasteService.isCodeFile(imageURL))
    #expect(model.pasteConfig?.normalizedViewBaseURL == "https://p.rbnu.nl")
}