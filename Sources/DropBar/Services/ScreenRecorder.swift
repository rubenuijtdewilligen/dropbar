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
        includeSystemAudio: Bool = false,
        includeMicrophone: Bool = false,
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
        configuration.capturesAudio = includeSystemAudio
        if includeSystemAudio {
            configuration.sampleRate = 48_000
            configuration.channelCount = 2
        }
        if #available(macOS 15.0, *), includeMicrophone {
            configuration.captureMicrophone = true
        }

        let folder = URL.moviesDirectory.appending(path: "DropBar", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let hasAudio = includeSystemAudio || includeMicrophone
        let writer = try RecordingWriter(
            file: folder.appending(path: ScreenshotService.fileName("mp4")),
            width: size.width,
            height: size.height,
            capturesAudio: hasAudio,
            onInterrupted: onInterrupted
        )
        let stream = SCStream(filter: filter, configuration: configuration, delegate: writer)
        try stream.addStreamOutput(writer, type: .screen, sampleHandlerQueue: writer.queue)
        if includeSystemAudio {
            try stream.addStreamOutput(writer, type: .audio, sampleHandlerQueue: writer.queue)
        }
        if #available(macOS 15.0, *), includeMicrophone {
            try stream.addStreamOutput(writer, type: .microphone, sampleHandlerQueue: writer.queue)
        }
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
    private let videoInput: AVAssetWriterInput
    private let audioInput: AVAssetWriterInput?
    private let onInterrupted: @Sendable () -> Void
    private var lastFrame: CMSampleBuffer?

    init(
        file: URL,
        width: Int,
        height: Int,
        capturesAudio: Bool,
        onInterrupted: @escaping @Sendable () -> Void
    ) throws {
        self.file = file
        self.onInterrupted = onInterrupted
        writer = try AVAssetWriter(outputURL: file, fileType: .mp4)

        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ])
        video.expectsMediaDataInRealTime = true
        writer.add(video)
        self.videoInput = video

        if capturesAudio {
            let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 48_000,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: 128_000,
            ])
            audio.expectsMediaDataInRealTime = true
            writer.add(audio)
            self.audioInput = audio
        } else {
            self.audioInput = nil
        }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard buffer.isValid else { return }

        if writer.status == .unknown, writer.startWriting() {
            writer.startSession(atSourceTime: buffer.presentationTimeStamp)
        }
        guard writer.status == .writing else { return }

        switch type {
        case .screen:
            guard let info = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false)
                      as? [[SCStreamFrameInfo: Any]],
                  let status = info.first?[.status] as? Int,
                  SCFrameStatus(rawValue: status) == .complete
            else { return }

            if videoInput.isReadyForMoreMediaData, videoInput.append(buffer) {
                lastFrame = buffer
            }
        case .audio:
            if let audioInput, audioInput.isReadyForMoreMediaData {
                audioInput.append(buffer)
            }
        case .microphone:
            if #available(macOS 15.0, *), let audioInput, audioInput.isReadyForMoreMediaData {
                audioInput.append(buffer)
            }
        @unknown default:
            break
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
                let now = CMClockGetTime(CMClockGetHostTimeClock())
                let timing = CMSampleTimingInfo(
                    duration: .invalid, presentationTimeStamp: now, decodeTimeStamp: .invalid
                )
                if videoInput.isReadyForMoreMediaData,
                   let copy = try? CMSampleBuffer(copying: lastFrame, withNewTiming: [timing]) {
                    videoInput.append(copy)
                }
                videoInput.markAsFinished()
                audioInput?.markAsFinished()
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