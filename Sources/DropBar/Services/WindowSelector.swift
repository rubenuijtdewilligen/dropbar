import AppKit
@preconcurrency import ScreenCaptureKit

@MainActor
final class WindowSelector {
    private var panel: NSPanel?

    /// Lets the user hover and click a window on the main display to record it.
    /// Returns nil on Esc.
    func select() async -> CGWindowID? {
        guard let screen = NSScreen.screens.first,
              let content = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        else { return nil }

        let ownPID = ProcessInfo.processInfo.processIdentifier
        let windows = content.windows.filter { window in
            window.isOnScreen
                && window.windowLayer == 0
                && window.frame.width >= 60
                && window.frame.height >= 40
                && window.owningApplication?.processID != ownPID
        }

        return await withCheckedContinuation { continuation in
            let panel = WindowKeyPanel(
                contentRect: screen.frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.level = .screenSaver
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.isReleasedWhenClosed = false

            let view = WindowSelectionView(
                frame: CGRect(origin: .zero, size: screen.frame.size),
                windows: windows
            )
            view.onFinish = { [weak self] windowID in
                self?.panel?.orderOut(nil)
                self?.panel = nil
                continuation.resume(returning: windowID)
            }
            panel.contentView = view
            self.panel = panel

            NSApp.activate()
            panel.makeKeyAndOrderFront(nil)
            panel.makeFirstResponder(view)
        }
    }
}

private final class WindowKeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

private final class WindowSelectionView: NSView {
    var onFinish: ((CGWindowID?) -> Void)?
    private let windows: [SCWindow]
    private var hovered: SCWindow?
    private var trackingArea: NSTrackingArea?

    override var isFlipped: Bool { true } // Top-left origin, like ScreenCaptureKit
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

    init(frame: NSRect, windows: [SCWindow]) {
        self.windows = windows
        super.init(frame: frame)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .activeAlways],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.25).setFill()
        bounds.fill()

        guard let frame = hovered?.frame else { return }
        NSColor.white.withAlphaComponent(0.12).setFill()
        frame.fill(using: .copy)
        NSColor.white.setStroke()
        let border = NSBezierPath(rect: frame)
        border.lineWidth = 2
        border.stroke()
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let match = windows.first { $0.frame.contains(point) }
        if match?.windowID != hovered?.windowID {
            hovered = match
            needsDisplay = true
        }
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let selected = windows.first { $0.frame.contains(point) } ?? hovered
        finish(selected?.windowID)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { finish(nil) } // Esc
    }

    private func finish(_ windowID: CGWindowID?) {
        onFinish?(windowID)
        onFinish = nil
    }
}