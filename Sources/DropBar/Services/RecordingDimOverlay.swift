import AppKit

@MainActor
final class RecordingDimOverlay {
    private var panel: NSPanel?

    /// Shows a click-through dim overlay over the main display, leaving `area` clear.
    /// `area` is in points from the top left of the main display (same as ScreenCaptureKit).
    func show(excluding area: CGRect) {
        hide()
        guard let screen = NSScreen.screens.first else { return }

        let panel = NSPanel(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let view = DimOverlayView(frame: CGRect(origin: .zero, size: screen.frame.size), clearRect: area)
        panel.contentView = view
        panel.orderFrontRegardless()
        self.panel = panel
    }

    func hide() {
        panel?.orderOut(nil)
        panel = nil
    }
}

private final class DimOverlayView: NSView {
    private let clearRect: CGRect

    override var isFlipped: Bool { true } // Top-left origin, like ScreenCaptureKit

    init(frame: CGRect, clearRect: CGRect) {
        self.clearRect = clearRect
        super.init(frame: frame)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.45).setFill()
        bounds.fill()

        clearRect.fill(using: .clear)

        NSColor.white.withAlphaComponent(0.6).setStroke()
        NSBezierPath(rect: clearRect).stroke()
    }
}