import Foundation
import Testing
@testable import DropBar

@Test func resolvesNestedJSONPaths() throws {
    let response = Data(#"{"url":"https://a.test/x","files":[{"url":"https://a.test/y"}]}"#.utf8)

    #expect(try TemplateEngine.resolve("{json:url}", response: response) == "https://a.test/x")
    #expect(try TemplateEngine.resolve("{json:files[0].url}", response: response) == "https://a.test/y")
}

@Test func reportsMissingValues() {
    #expect(throws: RequestError.missingValue("files[1].url")) {
        try TemplateEngine.resolve("{json:files[1].url}", response: Data(#"{"files":[]}"#.utf8))
    }
}

@Test func escapesInputInJSONBody() throws {
    let config = SxcuConfig(
        requestURL: "example.com/api",
        body: "JSON",
        data: #"{"destination":"{input}"}"#
    )
    let link = #"https://a.test/?q="quoted""#
    let request = try ShortenerService().makeRequest(link: link, config: config)
    let body = try #require(request.httpBody)
    let json = try JSONDecoder().decode([String: String].self, from: body)

    #expect(json["destination"] == link)
    #expect(request.url?.absoluteString == "https://example.com/api")
}