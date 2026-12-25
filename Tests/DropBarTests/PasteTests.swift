import Foundation
import Testing
@testable import DropBar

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