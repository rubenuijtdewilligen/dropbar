@preconcurrency import AVFoundation
@preconcurrency import ScreenCaptureKit

struct RecordingError: LocalizedError {
    var errorDescription: String? {
        String(localized: "error.recording", bundle: L10n.bundle)
    }
}

@MainActor
final class ScreenRecorder {
    private var stream: SCStream?
    private var writer: RecordingWriter?

    /// `area` is in points, measured from the top left of the main display.
    func start(
        area: CGRect? = nil,
        windowID: CGWindowID? = nil,
        includeOwnApp: Bool = false,
        onInterrupted: @escaping @Sendable () -> Void
    ) async throws {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)

        let filter: SCContentFilter
        let points: CGSize

        if let windowID {
            guard let window = content.windows.first(where: { $0.windowID == windowID })
            else { throw RecordingError() }
            filter = SCContentFilter(desktopIndependentWindow: window)
            points = window.frame.size
        } else {
            guard let display = content.displays.first(where: { $0.displayID == CGMainDisplayID() })
            else { throw RecordingError() }

            let excludedApps = includeOwnApp
                ? []
                : content.applications.filter {
                    $0.processID == ProcessInfo.processInfo.processIdentifier
                }
            filter = SCContentFilter(display: display, excludingApplications: excludedApps, exceptingWindows: [])
            points = area?.size ?? filter.contentRect.size
        }

        let size = Self.outputSize(points: points, scale: CGFloat(filter.pointPixelScale))

        let configuration = SCStreamConfiguration()
        if windowID == nil, let area { configuration.sourceRect = area }
        configuration.width = size.width
        configuration.height = size.height
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 30)
        configuration.queueDepth = 6
        configuration.showsCursor = true

        let folder = URL.moviesDirectory.appending(path: "DropBar", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let writer = try RecordingWriter(
            file: folder.appending(path: ScreenshotService.fileName("mp4")),
            width: size.width,
            height: size.height,
            onInterrupted: onInterrupted
        )
        let stream = SCStream(filter: filter, configuration: configuration, delegate: writer)
        try stream.addStreamOutput(writer, type: .screen, sampleHandlerQueue: writer.queue)
        try await stream.startCapture()

        self.writer = writer
        self.stream = stream
    }

    func stop() async throws -> URL {
        guard let stream, let writer else { throw RecordingError() }
        self.stream = nil
        self.writer = nil
        // Throws if macOS already stopped the stream; we still save the file.
        try? await stream.stopCapture()
        return try await writer.finish()
    }

    /// Even pixel dimensions, with the longest side limited to 3840 for H.264.
    nonisolated static func outputSize(points: CGSize, scale: CGFloat) -> (width: Int, height: Int) {
        let fit = min(1, 3840 / (max(points.width, points.height) * scale))
        func even(_ value: CGFloat) -> Int { max(2, Int(value * scale * fit) / 2 * 2) }
        return (even(points.width), even(points.height))
    }
}

/// All mutable state is accessed on `queue`.
private final class RecordingWriter: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    let queue = DispatchQueue(label: "nl.rbnu.dropbar.recording")

    private let file: URL
    private let writer: AVAssetWriter
    private let input: AVAssetWriterInput
    private let onInterrupted: @Sendable () -> Void
    private var lastFrame: CMSampleBuffer?

    init(file: URL, width: Int, height: Int, onInterrupted: @escaping @Sendable () -> Void) throws {
        self.file = file
        self.onInterrupted = onInterrupted
        writer = try AVAssetWriter(outputURL: file, fileType: .mp4)
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ])
        input.expectsMediaDataInRealTime = true
        writer.add(input)
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, buffer.isValid,
              let info = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false)
                  as? [[SCStreamFrameInfo: Any]],
              let status = info.first?[.status] as? Int,
              SCFrameStatus(rawValue: status) == .complete
        else { return }

        if writer.status == .unknown, writer.startWriting() {
            writer.startSession(atSourceTime: buffer.presentationTimeStamp)
        }
        if writer.status == .writing, input.isReadyForMoreMediaData, input.append(buffer) {
            lastFrame = buffer
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: any Error) {
        onInterrupted()
    }

    func finish() async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { [self] in
                guard writer.status == .writing, let lastFrame else {
                    continuation.resume(throwing: RecordingError())
                    return
                }
                // A still screen sends no new frames, so repeat the last one to keep the full duration.
                let now = CMClockGetTime(CMClockGetHostTimeClock())
                let timing = CMSampleTimingInfo(
                    duration: .invalid, presentationTimeStamp: now, decodeTimeStamp: .invalid
                )
                if input.isReadyForMoreMediaData,
                   let copy = try? CMSampleBuffer(copying: lastFrame, withNewTiming: [timing]) {
                    input.append(copy)
                }
                input.markAsFinished()
                writer.finishWriting { [self] in
                    if writer.status == .completed {
                        continuation.resume(returning: file)
                    } else {
                        continuation.resume(throwing: RecordingError())
                    }
                }
            }
        }
    }
}