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

        let captureMic: Bool
        if #available(macOS 15.0, *), includeMicrophone {
            configuration.captureMicrophone = true
            captureMic = true
        } else {
            captureMic = false
        }

        let folder = URL.moviesDirectory.appending(path: "DropBar", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let writer = try RecordingWriter(
            file: folder.appending(path: ScreenshotService.fileName("mp4")),
            width: size.width,
            height: size.height,
            capturesSystemAudio: includeSystemAudio,
            capturesMicrophone: captureMic,
            onInterrupted: onInterrupted
        )
        let stream = SCStream(filter: filter, configuration: configuration, delegate: writer)
        try stream.addStreamOutput(writer, type: .screen, sampleHandlerQueue: writer.queue)
        if includeSystemAudio {
            try stream.addStreamOutput(writer, type: .audio, sampleHandlerQueue: writer.queue)
        }
        if #available(macOS 15.0, *), captureMic {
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
    private let mixer: AudioStreamMixer?
    private let onInterrupted: @Sendable () -> Void
    private var sessionStarted = false
    private var lastFrame: CMSampleBuffer?

    init(
        file: URL,
        width: Int,
        height: Int,
        capturesSystemAudio: Bool,
        capturesMicrophone: Bool,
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

        let hasAudio = capturesSystemAudio || capturesMicrophone
        if hasAudio {
            let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 48_000,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: 128_000,
            ])
            audio.expectsMediaDataInRealTime = true
            writer.add(audio)
            self.audioInput = audio
            self.mixer = try AudioStreamMixer(
                hasSystemAudio: capturesSystemAudio,
                hasMicrophone: capturesMicrophone
            )
        } else {
            self.audioInput = nil
            self.mixer = nil
        }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard buffer.isValid else { return }

        if !sessionStarted {
            // Wacht op een volledig videobeeld of geldige audiobuffer zodat startTime klopt.
            if type == .screen {
                guard isCompleteFrame(buffer) else { return }
            }
            if writer.status == .unknown, writer.startWriting() {
                writer.startSession(atSourceTime: buffer.presentationTimeStamp)
                sessionStarted = true
            }
        }
        guard sessionStarted, writer.status == .writing else { return }

        switch type {
        case .screen:
            guard isCompleteFrame(buffer) else { return }
            if videoInput.isReadyForMoreMediaData, videoInput.append(buffer) {
                lastFrame = buffer
            }
            flushMixedAudio()

        case .audio:
            mixer?.appendSystemAudio(buffer)
            flushMixedAudio()

        case .microphone:
            if #available(macOS 15.0, *) {
                mixer?.appendMicrophoneAudio(buffer)
                flushMixedAudio()
            }

        @unknown default:
            break
        }
    }

    private func isCompleteFrame(_ buffer: CMSampleBuffer) -> Bool {
        guard let info = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false)
                  as? [[SCStreamFrameInfo: Any]],
              let status = info.first?[.status] as? Int
        else { return false }
        return SCFrameStatus(rawValue: status) == .complete
    }

    private func flushMixedAudio() {
        guard let mixer, let audioInput else { return }
        while audioInput.isReadyForMoreMediaData,
              let mixedBuffer = mixer.nextMixedSampleBuffer() {
            audioInput.append(mixedBuffer)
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
                flushMixedAudio()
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

/// Mixt optioneel systeemgeluid en microfoon naar één 48 kHz stereo PCM-stroom.
private final class AudioStreamMixer {
    private let sampleRate: Double = 48_000
    private let channels: AVAudioChannelCount = 2
    private let chunkFrames: AVAudioFrameCount = 1_024
    private let pcmFormat: AVAudioFormat

    private var systemQueue: [Float] = [] // interleaved L, R
    private var micQueue: [Float] = []    // interleaved L, R
    private var systemConverter: AVAudioConverter?
    private var micConverter: AVAudioConverter?
    private var nextSampleTime: Int64 = 0
    private var anchorPTS: CMTime?

    private let hasSystemAudio: Bool
    private let hasMicrophone: Bool

    init(hasSystemAudio: Bool, hasMicrophone: Bool) throws {
        self.hasSystemAudio = hasSystemAudio
        self.hasMicrophone = hasMicrophone
        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: channels,
            interleaved: true
        ) else {
            throw RecordingError()
        }
        self.pcmFormat = format
    }

    func appendSystemAudio(_ buffer: CMSampleBuffer) {
        append(buffer, to: &systemQueue, converter: &systemConverter)
    }

    func appendMicrophoneAudio(_ buffer: CMSampleBuffer) {
        append(buffer, to: &micQueue, converter: &micConverter)
    }

    private func append(
        _ buffer: CMSampleBuffer,
        to queue: inout [Float],
        converter: inout AVAudioConverter?
    ) {
        guard let formatDesc = CMSampleBufferGetFormatDescription(buffer),
              let asbdPtr = CMAudioFormatDescriptionGetStreamBasicDescription(formatDesc)
        else { return }

        let inputFormat = AVAudioFormat(streamDescription: asbdPtr)
        guard let inputFormat else { return }

        if converter == nil || converter?.inputFormat != inputFormat {
            converter = AVAudioConverter(from: inputFormat, to: pcmFormat)
        }
        guard let converter else { return }

        let frameCount = CMSampleBufferGetNumSamples(buffer)
        guard frameCount > 0,
              let pcmBuffer = AVAudioPCMBuffer(pcmFormat: inputFormat, frameCapacity: AVAudioFrameCount(frameCount))
        else { return }
        pcmBuffer.frameLength = AVAudioFrameCount(frameCount)

        let status = CMSampleBufferCopyPCMDataIntoAudioBufferList(
            buffer,
            at: 0,
            frameCount: Int32(frameCount),
            into: pcmBuffer.mutableAudioBufferList
        )
        guard status == noErr else { return }

        let ratio = sampleRate / inputFormat.sampleRate
        let outCapacity = AVAudioFrameCount(max(1, Int(Double(frameCount) * ratio) + 16))
        guard let convertedBuffer = AVAudioPCMBuffer(pcmFormat: pcmFormat, frameCapacity: outCapacity) else { return }

        var conversionError: NSError?
        var providedInput = false
        converter.convert(to: convertedBuffer, error: &conversionError) { _, outStatus in
            if providedInput {
                outStatus.pointee = .noDataNow
                return nil
            }
            providedInput = true
            outStatus.pointee = .haveData
            return pcmBuffer
        }

        guard conversionError == nil, let floatData = convertedBuffer.floatChannelData?[0] else { return }
        let totalSamples = Int(convertedBuffer.frameLength) * Int(channels)
        queue.append(contentsOf: UnsafeBufferPointer(start: floatData, count: totalSamples))
    }

    func nextMixedSampleBuffer() -> CMSampleBuffer? {
        let neededInterleaved = Int(chunkFrames) * Int(channels)

        // Wacht tot actieve bronnen genoeg samples hebben (of stilte vullen als één bron tijdelijk niets levert).
        let sysReady = !hasSystemAudio || systemQueue.count >= neededInterleaved
        let micReady = !hasMicrophone || micQueue.count >= neededInterleaved
        guard sysReady && micReady else { return nil }

        if anchorPTS == nil {
            anchorPTS = CMClockGetTime(CMClockGetHostTimeClock())
        }

        var mixed = [Float](repeating: 0, count: neededInterleaved)

        if hasSystemAudio {
            let sysChunk = systemQueue.prefix(neededInterleaved)
            systemQueue.removeFirst(sysChunk.count)
            for i in 0..<sysChunk.count {
                mixed[i] += sysChunk[i]
            }
        }

        if hasMicrophone {
            let micChunk = micQueue.prefix(neededInterleaved)
            micQueue.removeFirst(micChunk.count)
            for i in 0..<micChunk.count {
                mixed[i] += micChunk[i]
            }
        }

        // Voorkom clipping bij gelijktijdig hard geluid uit beide bronnen.
        for i in 0..<mixed.count {
            mixed[i] = max(-1.0, min(1.0, mixed[i]))
        }

        let pts = CMTime(value: nextSampleTime, timescale: Int32(sampleRate))
        nextSampleTime += Int64(chunkFrames)

        return makeSampleBuffer(from: mixed, frames: Int(chunkFrames), pts: pts)
    }

    private func makeSampleBuffer(from samples: [Float], frames: Int, pts: CMTime) -> CMSampleBuffer? {
        var asbd = AudioStreamBasicDescription(
            mSampleRate: sampleRate,
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked,
            mBytesPerPacket: UInt32(MemoryLayout<Float>.size) * channels,
            mFramesPerPacket: 1,
            mBytesPerFrame: UInt32(MemoryLayout<Float>.size) * channels,
            mChannelsPerFrame: channels,
            mBitsPerChannel: 32,
            mReserved: 0
        )

        var formatDesc: CMAudioFormatDescription?
        guard CMAudioFormatDescriptionCreate(
            allocator: kCFAllocatorDefault,
            asbd: &asbd,
            layoutSize: 0,
            layout: nil,
            magicCookieSize: 0,
            magicCookie: nil,
            extensions: nil,
            formatDescriptionOut: &formatDesc
        ) == noErr, let formatDesc else { return nil }

        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: Int32(sampleRate)),
            presentationTimeStamp: pts,
            decodeTimeStamp: .invalid
        )

        var sampleBuffer: CMSampleBuffer?
        let dataBytes = samples.count * MemoryLayout<Float>.size
        let status = samples.withUnsafeBytes { rawBuffer -> OSStatus in
            guard let baseAddress = rawBuffer.baseAddress else { return -1 }
            var blockBuffer: CMBlockBuffer?
            let createStatus = CMBlockBufferCreateWithMemoryBlock(
                allocator: kCFAllocatorDefault,
                memoryBlock: nil,
                blockLength: dataBytes,
                blockAllocator: kCFAllocatorDefault,
                customBlockSource: nil,
                offsetToData: 0,
                dataLength: dataBytes,
                flags: 0,
                blockBufferOut: &blockBuffer
            )
            guard createStatus == kCMBlockBufferNoErr, let blockBuffer else { return createStatus }

            let copyStatus = CMBlockBufferReplaceDataBytes(
                with: baseAddress,
                blockBuffer: blockBuffer,
                offsetIntoDestination: 0,
                dataLength: dataBytes
            )
            guard copyStatus == kCMBlockBufferNoErr else { return copyStatus }

            return CMSampleBufferCreateReady(
                allocator: kCFAllocatorDefault,
                dataBuffer: blockBuffer,
                formatDescription: formatDesc,
                sampleCount: frames,
                sampleTimingEntryCount: 1,
                sampleTimingArray: &timing,
                sampleSizeEntryCount: 0,
                sampleSizeArray: nil,
                sampleBufferOut: &sampleBuffer
            )
        }

        return status == noErr ? sampleBuffer : nil
    }
}