import AppKit
import UniformTypeIdentifiers

@MainActor
enum OpenPanel {
    static func chooseConfigs() -> [URL] {
        let panel = NSOpenPanel()
        panel.message = String(localized: "panel.importConfigs", bundle: L10n.bundle)
        panel.allowedContentTypes = [UTType(filenameExtension: "sxcu"), .json].compactMap { $0 }
        panel.allowsMultipleSelection = true
        return run(panel)
    }

    static func chooseUploadFile() -> URL? {
        let panel = NSOpenPanel()
        panel.message = String(localized: "panel.uploadFile", bundle: L10n.bundle)
        return run(panel).first
    }

    private static func run(_ panel: NSOpenPanel) -> [URL] {
        panel.canChooseDirectories = false
        NSApp.activate()
        return panel.runModal() == .OK ? panel.urls : []
    }
}