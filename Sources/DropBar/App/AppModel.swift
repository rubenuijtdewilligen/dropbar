import Foundation
import Observation

@MainActor
@Observable
final class AppModel {
    private(set) var status: AppStatus = .ready
    private(set) var configs: [StoredConfig] = []

    var selectedUploaderID: UUID? {
        didSet { UserDefaults.standard.set(selectedUploaderID?.uuidString, forKey: Keys.uploader) }
    }

    var selectedShortenerID: UUID? {
        didSet { UserDefaults.standard.set(selectedShortenerID?.uuidString, forKey: Keys.shortener) }
    }

    var uploaders: [StoredConfig] { configs.filter(\.config.supportsUpload) }
    var shorteners: [StoredConfig] { configs.filter(\.config.supportsURLShortening) }

    @ObservationIgnored private let colorPicker = ColorPickerService()
    @ObservationIgnored private let store = ConfigStore()

    private enum Keys {
        static let uploader = "selectedUploaderID"
        static let shortener = "selectedShortenerID"
    }

    init() {
        selectedUploaderID = UserDefaults.standard.string(forKey: Keys.uploader).flatMap(UUID.init)
        selectedShortenerID = UserDefaults.standard.string(forKey: Keys.shortener).flatMap(UUID.init)
        reloadConfigs()
    }

    func pickColor() {
        status = .pickingColor
        colorPicker.pickColor { [weak self] hex in
            if let hex {
                self?.status = .copied(hex)
            } else {
                self?.status = .colorCancelled
            }
        }
    }

    func importConfigs() {
        let urls = ConfigOpenPanel.chooseFiles()
        guard !urls.isEmpty else { return }

        var failedFile: String?
        for url in urls {
            do {
                try store.importConfig(from: url)
            } catch {
                failedFile = url.lastPathComponent
            }
        }

        reloadConfigs()
        status = failedFile.map { .importFailed($0) } ?? .imported(urls.count)
    }

    func removeConfig(_ stored: StoredConfig) {
        do {
            try store.remove(id: stored.id)
            status = .removed(stored.config.displayName)
        } catch {
            status = .removeFailed(stored.config.displayName)
        }
        reloadConfigs()
    }

    private func reloadConfigs() {
        configs = store.load()

        // Keep a valid selection whenever a compatible config exists.
        if !uploaders.contains(where: { $0.id == selectedUploaderID }) {
            selectedUploaderID = uploaders.first?.id
        }
        if !shorteners.contains(where: { $0.id == selectedShortenerID }) {
            selectedShortenerID = shorteners.first?.id
        }
    }
}