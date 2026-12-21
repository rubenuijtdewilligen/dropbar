import AppKit

@MainActor
final class AreaSelector {
    private var panel: NSPanel?

    /// Returns the dragged rectangle on the main display, or nil after Esc or a tiny drag.
    func select() async -> CGRect? {
        guard let screen = NSScreen.screens.first else { return nil }

        return await withCheckedContinuation { continuation in
            let panel = KeyPanel(
                contentRect: screen.frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.level = .screenSaver
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.isReleasedWhenClosed = false

            let view = SelectionView(frame: CGRect(origin: .zero, size: screen.frame.size))
            view.onFinish = { [weak self] rect in
                self?.panel?.orderOut(nil)
                self?.panel = nil
                continuation.resume(returning: rect)
            }
            panel.contentView = view
            self.panel = panel

            NSApp.activate()
            panel.makeKeyAndOrderFront(nil)
            panel.makeFirstResponder(view)
        }
    }
}

private final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

private final class SelectionView: NSView {
    var onFinish: ((CGRect?) -> Void)?
    private var start: CGPoint?
    private var selection = CGRect.zero

    override var isFlipped: Bool { true } // Top-left origin, like ScreenCaptureKit
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.3).setFill()
        bounds.fill()
        NSColor.white.withAlphaComponent(0.1).setFill()
        selection.fill(using: .copy)
        NSColor.white.setStroke()
        NSBezierPath(rect: selection).stroke()
    }

    override func mouseDown(with event: NSEvent) {
        start = convert(event.locationInWindow, from: nil)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start else { return }
        let end = convert(event.locationInWindow, from: nil)
        selection = CGRect(
            x: min(start.x, end.x), y: min(start.y, end.y),
            width: abs(end.x - start.x), height: abs(end.y - start.y)
        ).intersection(bounds)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        finish(selection.width >= 16 && selection.height >= 16 ? selection.integral : nil)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { finish(nil) } // Esc
    }

    private func finish(_ rect: CGRect?) {
        onFinish?(rect)
        onFinish = nil
    }
}