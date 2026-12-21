import AppKit

@MainActor
enum Clipboard {
    static func webURL() -> String? {
        guard let text = NSPasteboard.general.string(forType: .string)?
                  .trimmingCharacters(in: .whitespacesAndNewlines),
              !text.contains(where: \.isWhitespace),
              let url = URL(string: text),
              ["http", "https"].contains(url.scheme?.lowercased()),
              url.host() != nil
        else { return nil }
        return text
    }

    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    static func copyImage(at file: URL) throws {
        let data = try Data(contentsOf: file)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setData(data, forType: .png)
    }

    static func copyFile(_ file: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([file as NSURL])
    }
}