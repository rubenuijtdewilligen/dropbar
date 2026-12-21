import Foundation

enum AppLanguage: String, CaseIterable, Sendable {
    case system, en, nl
}

enum L10n {
    static let languageKey = "appLanguage"

    static var language: AppLanguage {
        UserDefaults.standard.string(forKey: languageKey).flatMap(AppLanguage.init) ?? .system
    }

    static var bundle: Bundle {
        guard language != .system,
              let path = base.path(forResource: language.rawValue, ofType: "lproj"),
              let localized = Bundle(path: path)
        else { return base }
        return localized
    }

    /// Uses the copy inside DropBar.app when bundled, and SwiftPM's bundle for `swift run`.
    private static let base: Bundle = {
        if let url = Bundle.main.resourceURL?.appending(path: "DropBar_DropBar.bundle"),
           let bundle = Bundle(url: url) {
            return bundle
        }
        return .module
    }()
}