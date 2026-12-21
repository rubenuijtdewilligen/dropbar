import AppKit

let iconset = URL(filePath: NSTemporaryDirectory()).appending(path: "AppIcon.iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func render(pixels: Int, name: String) throws {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)

    let scale = NSAffineTransform()
    scale.scale(by: CGFloat(pixels) / 1024) // Draw on a 1024 x 1024 canvas
    scale.concat()

    // Background
    let background = NSBezierPath(
        roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185
    )
    NSGradient(
        starting: NSColor(red: 0.29, green: 0.20, blue: 0.75, alpha: 1),
        ending: NSColor(red: 0.16, green: 0.62, blue: 0.96, alpha: 1)
    )!.draw(in: background, angle: 90)

    Logo.draw(in: NSRect(x: 182, y: 287, width: 660, height: 449), color: .white, lineWidth: 56)

    let png = bitmap.representation(using: .png, properties: [:])!
    try png.write(to: iconset.appending(path: "\(name).png"))
}

for size in [16, 32, 128, 256, 512] {
    try render(pixels: size, name: "icon_\(size)x\(size)")
    try render(pixels: size * 2, name: "icon_\(size)x\(size)@2x")
}

let iconutil = Process()
iconutil.executableURL = URL(filePath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", "Support/AppIcon.icns"]
try iconutil.run()
iconutil.waitUntilExit()
exit(iconutil.terminationStatus)