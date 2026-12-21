import AppKit

/// A drop handlebar seen from the front, shared by the app icon and the menu bar.
enum Logo {
    /// `lineWidth` is in design units. The design is 764 x 520.
    static func draw(in rect: NSRect, color: NSColor, lineWidth: CGFloat) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }

        let scale = min(rect.width / 764, rect.height / 520)
        let transform = NSAffineTransform()
        transform.translateX(by: rect.midX, yBy: rect.midY)
        transform.scale(by: scale)
        transform.translateX(by: -512, yBy: -510)
        transform.concat()

        color.setStroke()

        for mirrored in [false, true] {
            func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
                NSPoint(x: mirrored ? 1024 - x : x, y: y)
            }

            // Top, shoulder, drop and the end that sweeps back
            let bar = NSBezierPath()
            bar.move(to: point(512, 660))
            bar.line(to: point(330, 660))
            bar.curve(to: point(245, 590), controlPoint1: point(280, 660), controlPoint2: point(250, 640))
            bar.curve(to: point(170, 390), controlPoint1: point(238, 510), controlPoint2: point(170, 480))
            bar.curve(to: point(310, 290), controlPoint1: point(170, 300), controlPoint2: point(225, 275))
            bar.lineWidth = lineWidth
            bar.lineCapStyle = .round
            bar.stroke()

            // Brake hood
            let hood = NSBezierPath()
            hood.move(to: point(290, 658))
            hood.line(to: point(265, 735))
            hood.lineWidth = lineWidth * 1.2
            hood.lineCapStyle = .round
            hood.stroke()
        }

        // Stem clamp
        let clamp = NSBezierPath()
        clamp.move(to: NSPoint(x: 462, y: 660))
        clamp.line(to: NSPoint(x: 562, y: 660))
        clamp.lineWidth = lineWidth * 1.7
        clamp.stroke()
    }

    /// A template image, so macOS colors it for light and dark menu bars.
    static func menuBarImage(recording: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 24, height: 16), flipped: false) { _ in
            draw(in: NSRect(x: 0, y: 0, width: 22, height: 16), color: .black, lineWidth: 65)
            guard recording, let context = NSGraphicsContext.current else { return true }

            // Cut a gap around the badge, draw it, then cut out the stop square.
            context.compositingOperation = .clear
            NSBezierPath(ovalIn: NSRect(x: 13.5, y: -1, width: 11, height: 11)).fill()
            context.compositingOperation = .sourceOver
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: 14.5, y: 0, width: 9, height: 9)).fill()
            context.compositingOperation = .clear
            NSBezierPath(rect: NSRect(x: 17.25, y: 2.75, width: 3.5, height: 3.5)).fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}