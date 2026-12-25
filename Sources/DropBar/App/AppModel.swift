import Foundation
import Observation
import ScreenCaptureKit

enum RecordingMode: Sendable {
    case area, window, fullScreen
}

@MainActor
@Observable
final class AppModel {
    private(set) var status: AppStatus = .ready
    private(set) var configs: [StoredConfig] = []
    private(set) var isBusy = false
    private(set) var isRecording = false

    var selectedUploaderID: UUID? {
        didSet { UserDefaults.standard.set(selectedUploaderID?.uuidString, forKey: Keys.uploader) }
    }

    var selectedShortenerID: UUID? {
        didSet { UserDefaults.standard.set(selectedShortenerID?.uuidString, forKey: Keys.shortener) }
    }

    var autoUploadScreenshots = UserDefaults.standard.bool(forKey: "autoUploadScreenshots") {
        didSet { UserDefaults.standard.set(autoUploadScreenshots, forKey: "autoUploadScreenshots") }
    }

    var saveRecordingAsGIF = UserDefaults.standard.bool(forKey: "saveRecordingAsGIF") {
        didSet { UserDefaults.standard.set(saveRecordingAsGIF, forKey: "saveRecordingAsGIF") }
    }

    var includeDropBarInRecordings = UserDefaults.standard.bool(forKey: "includeDropBarInRecordings") {
        didSet { UserDefaults.standard.set(includeDropBarInRecordings, forKey: "includeDropBarInRecordings") }
    }

    var dimOutsideRecordingArea = UserDefaults.standard.bool(forKey: "dimOutsideRecordingArea") {
        didSet { UserDefaults.standard.set(dimOutsideRecordingArea, forKey: "dimOutsideRecordingArea") }
    }

    var recordSystemAudio = UserDefaults.standard.bool(forKey: "recordSystemAudio") {
        didSet { UserDefaults.standard.set(recordSystemAudio, forKey: "recordSystemAudio") }
    }

    var recordMicrophone = UserDefaults.standard.bool(forKey: "recordMicrophone") {
        didSet { UserDefaults.standard.set(recordMicrophone, forKey: "recordMicrophone") }
    }

    var pasteConfig: PasteConfig? {
        didSet {
            if let pasteConfig, let data = try? JSONEncoder().encode(pasteConfig) {
                UserDefaults.standard.set(data, forKey: Keys.pasteConfig)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.pasteConfig)
            }
        }
    }

    var language = L10n.language {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: L10n.languageKey) }
    }

    var uploaders: [StoredConfig] { configs.filter(\.config.supportsUpload) }
    var shorteners: [StoredConfig] { configs.filter(\.config.supportsURLShortening) }

    @ObservationIgnored private let colorPicker = ColorPickerService()
    @ObservationIgnored private let store = ConfigStore()
    @ObservationIgnored private let shortener = ShortenerService()
    @ObservationIgnored private let uploader = UploadService()
    @ObservationIgnored private let screenshots = ScreenshotService()
    @ObservationIgnored private let pasteService = PasteService()
    @ObservationIgnored private let recorder = ScreenRecorder()
    @ObservationIgnored private let areaSelector = AreaSelector()
    @ObservationIgnored private let dimOverlay = RecordingDimOverlay()
    @ObservationIgnored private let windowSelector = WindowSelector()

    private enum Keys {
        static let uploader = "selectedUploaderID"
        static let shortener = "selectedShortenerID"
        static let pasteConfig = "pasteConfig"
    }

    init() {
        selectedUploaderID = UserDefaults.standard.string(forKey: Keys.uploader).flatMap(UUID.init)
        selectedShortenerID = UserDefaults.standard.string(forKey: Keys.shortener).flatMap(UUID.init)
        if let data = UserDefaults.standard.data(forKey: Keys.pasteConfig) {
            pasteConfig = try? JSONDecoder().decode(PasteConfig.self, from: data)
        }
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

    func shortenClipboardURL() {
        guard !isBusy,
              let config = shorteners.first(where: { $0.id == selectedShortenerID })?.config
        else { return }

        guard let link = Clipboard.webURL() else {
            status = .failed(.invalidClipboard)
            return
        }

        status = .shortening
        copyLink { [shortener] in
            try await shortener.shorten(link, using: config)
        }
    }

    func uploadFile() {
        guard !isBusy, let file = OpenPanel.chooseUploadFile() else { return }

        if PasteService.isCodeFile(file),
           let pasteConfig,
           !pasteConfig.baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            status = .uploading(file.lastPathComponent)
            copyLink { [pasteService] in
                try await pasteService.upload(file, using: pasteConfig)
            }
            return
        }

        guard let config = uploaders.first(where: { $0.id == selectedUploaderID })?.config else {
            return
        }

        status = .uploading(file.lastPathComponent)
        copyLink { [uploader] in
            try await uploader.upload(file, using: config)
        }
    }

    func takeScreenshot(_ mode: ScreenshotMode) {
        guard !isBusy, !isRecording else { return }
        guard ScreenshotService.ensurePermission() else {
            status = .screenPermissionNeeded
            return
        }

        isBusy = true
        Task {
            defer { isBusy = false }
            do {
                // Give the menu window time to close.
                try await Task.sleep(for: .milliseconds(300))

                guard let file = try await screenshots.capture(mode) else {
                    status = .captureCancelled
                    return
                }
                defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }

                try Clipboard.copyImage(at: file)

                guard autoUploadScreenshots,
                    let config = uploaders.first(where: { $0.id == selectedUploaderID })?.config
                else {
                    status = .imageCopied
                    return
                }

                status = .uploading(file.lastPathComponent)
                let link = try await uploader.upload(file, using: config)
                Clipboard.copy(link)
                status = .copied(link)
            } catch {
                status = .failed(RequestError(error))
            }
        }
    }

    func startRecording(_ mode: RecordingMode) {
        guard !isBusy, !isRecording else { return }
        guard ScreenshotService.ensurePermission() else {
            status = .screenPermissionNeeded
            return
        }

        isBusy = true

        let onInterrupted: @Sendable () -> Void = { [weak self] in
            Task { @MainActor [weak self] in self?.stopRecording() }
        }

        Task {
            defer { isBusy = false }
            do {
                try await Task.sleep(for: .milliseconds(300))

                var area: CGRect?
                var windowID: CGWindowID?

                switch mode {
                case .area:
                    guard let selected = await areaSelector.select() else {
                        status = .captureCancelled
                        return
                    }
                    area = selected
                case .window:
                    guard let selectedID = await windowSelector.select() else {
                        status = .captureCancelled
                        return
                    }
                    windowID = selectedID
                case .fullScreen:
                    break
                }

                try await recorder.start(
                    area: area,
                    windowID: windowID,
                    includeOwnApp: includeDropBarInRecordings,
                    includeSystemAudio: recordSystemAudio,
                    includeMicrophone: recordMicrophone,
                    onInterrupted: onInterrupted
                )
                if let area, dimOutsideRecordingArea {
                    dimOverlay.show(excluding: area)
                }
                isRecording = true
                status = .recording
            } catch {
                status = .failed(RequestError(error))
            }
        }
    }

    func stopRecording() {
        guard isRecording, !isBusy else { return }
        isRecording = false
        isBusy = true
        dimOverlay.hide()
        status = .savingRecording

        Task {
            defer { isBusy = false }
            do {
                var file = try await recorder.stop()

                if saveRecordingAsGIF {
                    status = .convertingToGIF
                    file = try await GIFConverter.convert(file)
                }

                guard autoUploadScreenshots,
                    let config = uploaders.first(where: { $0.id == selectedUploaderID })?.config
                else {
                    Clipboard.copyFile(file)
                    status = .recordingSaved
                    return
                }

                status = .uploading(file.lastPathComponent)
                let link = try await uploader.upload(file, using: config)
                Clipboard.copy(link)
                status = .copied(link)
            } catch {
                status = .failed(RequestError(error))
            }
        }
    }

    func importConfigs() {
        let urls = OpenPanel.chooseConfigs()
        guard !urls.isEmpty else { return }

        var failedFile: String?
        var count = 0
        for url in urls {
            do {
                if try store.importConfig(from: url) { count += 1 }
            } catch {
                failedFile = url.lastPathComponent
            }
        }

        reloadConfigs()
        if let failedFile {
            status = .importFailed(failedFile)
        } else {
            status = count == 0 ? .alreadyImported : .imported(count)
        }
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

    /// Runs a request and copies the resulting link to the clipboard.
    private func copyLink(from operation: @escaping @Sendable () async throws -> String) {
        isBusy = true
        Task {
            defer { isBusy = false }
            do {
                let link = try await operation()
                Clipboard.copy(link)
                status = .copied(link)
            } catch {
                status = .failed(RequestError(error))
            }
        }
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