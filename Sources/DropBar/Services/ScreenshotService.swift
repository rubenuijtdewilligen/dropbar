import CoreGraphics
import Foundation

enum ScreenshotMode: Sendable {
    case area, window, fullScreen

    var arguments: [String] {
        switch self {
        case .area: ["-i"]              // Space switches to window selection
        case .window: ["-i", "-W", "-o"] // -o leaves out the window shadow
        case .fullScreen: ["-m"]        // Main display only
        }
    }
}

struct ScreenshotService: Sendable {
    /// Asks for Screen Recording permission if it hasn't been granted.
    static func ensurePermission() -> Bool {
        CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess()
    }

    static func fileName(_ fileExtension: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return "DropBar-\(formatter.string(from: .now)).\(fileExtension)"
    }

    /// Returns a PNG in its own temporary folder, or nil if the user cancels.
    func capture(_ mode: ScreenshotMode) async throws -> URL? {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "DropBar-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let file = folder.appending(path: Self.fileName("png"))

        let process = Process()
        process.executableURL = URL(filePath: "/usr/sbin/screencapture")
        process.arguments = mode.arguments + [file.path]

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            process.terminationHandler = { _ in continuation.resume() }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(throwing: error)
            }
        }

        guard FileManager.default.fileExists(atPath: file.path) else {
            try? FileManager.default.removeItem(at: folder)
            return nil
        }
        return file
    }
}