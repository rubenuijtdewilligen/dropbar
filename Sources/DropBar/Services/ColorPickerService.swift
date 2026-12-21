import AppKit
import SwiftUI

@MainActor
final class ColorPickerService {
    private var activeSampler: NSColorSampler?

    /// Opens the native macOS color sampler and copies the selected HEX color to the clipboard.
    func pickColor(onComplete: @escaping @MainActor (String?) -> Void) {
        let sampler = NSColorSampler()
        activeSampler = sampler

        sampler.show { [weak self] selectedColor in
            var hexToCopy: String?
            if let selectedColor, let hex = selectedColor.hexString() {
                hexToCopy = hex
            }

            Task { @MainActor [weak self] in
                self?.activeSampler = nil

                if let hexToCopy {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(hexToCopy, forType: .string)
                }

                onComplete(hexToCopy)
            }
        }
    }
}

private extension NSColor {
    /// Converts the color to an uppercase #RRGGBB string in sRGB color space.
    func hexString() -> String? {
        guard let srgbColor = usingColorSpace(.sRGB) else {
            return nil
        }

        let red = Int(round(srgbColor.redComponent * 255))
        let green = Int(round(srgbColor.greenComponent * 255))
        let blue = Int(round(srgbColor.blueComponent * 255))

        return String(format: "#%02X%02X%02X", red, green, blue)
    }
}
