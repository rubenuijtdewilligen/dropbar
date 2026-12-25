import Foundation

struct PasteConfig: Codable, Equatable, Sendable {
    var baseURL: String
    var viewBaseURL: String?

    var normalizedBaseURL: String {
        var trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.contains("://") {
            trimmed = "https://\(trimmed)"
        }
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        return trimmed
    }

    var normalizedViewBaseURL: String {
        let raw = (viewBaseURL?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
            $0.isEmpty ? nil : $0
        } ?? normalizedBaseURL
        var trimmed = raw
        if !trimmed.contains("://") {
            trimmed = "https://\(trimmed)"
        }
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        return trimmed
    }
}

struct PasteService: Sendable {
    private let session: URLSession

    init(session: URLSession = URLSession(configuration: .ephemeral)) {
        self.session = session
    }

    static let codeExtensions: Set<String> = [
        "c", "h", "cpp", "cc", "cxx", "hpp", "m", "mm", "swift",
        "js", "mjs", "cjs", "jsx", "ts", "mts", "cts", "tsx",
        "py", "rb", "php", "go", "rs", "java", "kt", "kts", "scala",
        "cs", "fs", "vb", "dart", "lua", "pl", "pm", "r", "jl",
        "sh", "bash", "zsh", "fish", "ps1", "bat", "cmd",
        "html", "htm", "css", "scss", "sass", "less", "xml", "svg",
        "json", "jsonc", "yaml", "yml", "toml", "ini", "cfg", "conf", "env",
        "md", "markdown", "mdx", "rst", "tex", "sql", "graphql", "gql",
        "dockerfile", "makefile", "cmake", "tf", "hcl", "nix", "diff", "patch", "log"
    ]

    static func isCodeFile(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        if !ext.isEmpty && codeExtensions.contains(ext) {
            return true
        }
        let name = url.lastPathComponent.lowercased()
        return ["dockerfile", "makefile", "rakefile", "gemfile", "procfile"].contains(name)
    }

    static func contentType(for url: URL) -> String {
        let ext = url.pathExtension.lowercased()
        let mapped: [String: String] = [
            "swift": "text/swift",
            "js": "text/javascript",
            "mjs": "text/javascript",
            "cjs": "text/javascript",
            "jsx": "text/jsx",
            "ts": "text/typescript",
            "mts": "text/typescript",
            "cts": "text/typescript",
            "tsx": "text/tsx",
            "py": "text/x-python",
            "rb": "text/x-ruby",
            "php": "text/x-php",
            "go": "text/x-go",
            "rs": "text/x-rust",
            "java": "text/x-java",
            "kt": "text/x-kotlin",
            "kts": "text/x-kotlin",
            "c": "text/x-c",
            "h": "text/x-c",
            "cpp": "text/x-c++",
            "cc": "text/x-c++",
            "cxx": "text/x-c++",
            "hpp": "text/x-c++",
            "cs": "text/x-csharp",
            "sh": "text/x-sh",
            "bash": "text/x-sh",
            "zsh": "text/x-sh",
            "html": "text/html",
            "htm": "text/html",
            "css": "text/css",
            "scss": "text/x-scss",
            "json": "application/json",
            "jsonc": "application/json",
            "yaml": "text/yaml",
            "yml": "text/yaml",
            "toml": "text/toml",
            "xml": "application/xml",
            "md": "text/markdown",
            "markdown": "text/markdown",
            "sql": "text/x-sql",
            "diff": "text/x-diff",
            "patch": "text/x-diff"
        ]
        if let specific = mapped[ext] {
            return specific
        }
        if url.lastPathComponent.lowercased() == "dockerfile" {
            return "text/x-dockerfile"
        }
        return "text/plain; charset=utf-8"
    }

    func upload(_ file: URL, using config: PasteConfig) async throws -> String {
        let base = config.normalizedBaseURL
        guard !base.isEmpty,
              let endpoint = URL(string: "\(base)/post"),
              endpoint.host != nil
        else {
            throw RequestError.invalidRequestURL
        }

        let data: Data
        do {
            data = try Data(contentsOf: file)
        } catch {
            throw RequestError.file(error.localizedDescription)
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.httpBody = data
        request.setValue(Self.contentType(for: file), forHTTPHeaderField: "Content-Type")
        request.setValue("DropBar (+https://github.com/rubenuijtdewilligen/dropbar)", forHTTPHeaderField: "User-Agent")

        let (responseData, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw RequestError.http(http.statusCode)
        }

        struct PasteResponse: Decodable {
            let key: String?
        }

        let decoded = try? JSONDecoder().decode(PasteResponse.self, from: responseData)
        let key = decoded?.key?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let key, !key.isEmpty else {
            throw RequestError.emptyResponse
        }

        return "\(config.normalizedViewBaseURL)/\(key)"
    }
}