import Foundation

enum L10n {
    /// Uses the copy inside DropBar.app when bundled, and SwiftPM's bundle for `swift run`.
    static let bundle: Bundle = {
        if let url = Bundle.main.resourceURL?.appending(path: "DropBar_DropBar.bundle"),
           let bundle = Bundle(url: url) {
            return bundle
        }
        return .module
    }()
}