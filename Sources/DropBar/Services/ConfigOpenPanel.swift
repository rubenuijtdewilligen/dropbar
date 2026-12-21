import AppKit
import UniformTypeIdentifiers

@MainActor
enum ConfigOpenPanel {
    static func chooseFiles() -> [URL] {
        let panel = NSOpenPanel()
        panel.message = String(localized: "panel.importConfigs", bundle: L10n.bundle)
        panel.allowedContentTypes = [UTType(filenameExtension: "sxcu"), .json].compactMap { $0 }
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false

        NSApp.activate()
        return panel.runModal() == .OK ? panel.urls : []
    }
}