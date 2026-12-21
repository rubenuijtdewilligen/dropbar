@preconcurrency import AVFoundation
import ImageIO
import UniformTypeIdentifiers

enum GIFError: LocalizedError {
    case tooLong, failed

    var errorDescription: String? {
        switch self {
        case .tooLong: String(localized: "error.gifTooLong", bundle: L10n.bundle)
        case .failed: String(localized: "error.gifFailed", bundle: L10n.bundle)
        }
    }
}

enum GIFConverter {
    static let framesPerSecond = 10
    static let maximumSeconds = 60.0

    static func frameCount(for seconds: Double) -> Int {
        max(1, Int((seconds * Double(framesPerSecond)).rounded(.up)))
    }

    /// Replaces the video with a looping GIF. The video is kept if this throws.
    static func convert(_ video: URL) async throws -> URL {
        let asset = AVURLAsset(url: video)
        let seconds = try await asset.load(.duration).seconds
        // Allow a little slack for the time it takes to stop.
        guard seconds <= maximumSeconds + 0.5 else { throw GIFError.tooLong }

        let generator = AVAssetImageGenerator(asset: asset)
        generator.maximumSize = CGSize(width: 960, height: 960)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero

        let count = frameCount(for: seconds)
        let output = video.deletingPathExtension().appendingPathExtension("gif")
        guard let destination = CGImageDestinationCreateWithURL(
            output as CFURL, UTType.gif.identifier as CFString, count, nil
        ) else { throw GIFError.failed }

        CGImageDestinationSetProperties(destination, [
            kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]
        ] as CFDictionary)
        let frameProperties = [
            kCGImagePropertyGIFDictionary: [
                kCGImagePropertyGIFDelayTime: 1.0 / Double(framesPerSecond)
            ]
        ] as CFDictionary

        for index in 0..<count {
            let time = CMTime(value: CMTimeValue(index), timescale: CMTimeScale(framesPerSecond))
            let image = try await generator.image(at: time).image
            CGImageDestinationAddImage(destination, image, frameProperties)
        }

        guard CGImageDestinationFinalize(destination) else {
            try? FileManager.default.removeItem(at: output)
            throw GIFError.failed
        }
        try? FileManager.default.removeItem(at: video)
        return output
    }
}