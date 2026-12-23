import AppKit

// Finder renders the two file icons and their localized labels over this artwork.
let directory = URL(fileURLWithPath: CommandLine.arguments[1])
let width = 600, height = 374
let navy = NSColor(srgbRed: 0.055, green: 0.145, blue: 0.28, alpha: 1)
let blue = NSColor(srgbRed: 0.13, green: 0.40, blue: 0.77, alpha: 1)
for scale in [1, 2] {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width * scale,
        pixelsHigh: height * scale, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: width, height: height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let bounds = NSRect(x: 0, y: 0, width: width, height: height)
    NSGradient(starting: NSColor(srgbRed: 0.94, green: 0.97, blue: 1, alpha: 1),
               ending: NSColor(srgbRed: 0.83, green: 0.90, blue: 0.99, alpha: 1))!
        .draw(in: bounds, angle: -65)
    func label(_ string: String, y: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color
        ]
        let text = string as NSString
        let dims = text.size(withAttributes: attributes)
        text.draw(at: NSPoint(x: (600 - dims.width) / 2, y: 374 - y - dims.height / 2),
                  withAttributes: attributes)
    }
    label("MacMonitor", y: 43, size: 29, weight: .bold, color: navy)
    label("将「桌面监控」拖入右侧的「应用程序」文件夹", y: 83, size: 16, weight: .medium, color: navy)
    label("Drag the app into the Applications folder.", y: 107, size: 13, weight: .regular,
          color: navy.withAlphaComponent(0.76))
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 271, y: 174))
    arrow.line(to: NSPoint(x: 329, y: 174))
    arrow.move(to: NSPoint(x: 314, y: 189))
    arrow.line(to: NSPoint(x: 329, y: 174))
    arrow.line(to: NSPoint(x: 314, y: 159))
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.lineWidth = 5
    blue.setStroke()
    arrow.stroke()
    for idx in 0..<3 {
        let path = NSBezierPath()
        let offset = CGFloat(idx) * 7
        path.move(to: NSPoint(x: 0, y: 42 - offset))
        path.curve(to: NSPoint(x: 240, y: 15 - offset),
                   controlPoint1: NSPoint(x: 80, y: 60 - offset), controlPoint2: NSPoint(x: 133, y: 0))
        path.curve(to: NSPoint(x: 600, y: 55 - offset),
                   controlPoint1: NSPoint(x: 425, y: 39 - offset), controlPoint2: NSPoint(x: 510, y: -6))
        path.line(to: NSPoint(x: 600, y: 0)); path.line(to: .zero); path.close()
        blue.withAlphaComponent(0.063).setFill()
        path.fill()
    }
    label("Apple Silicon   ·   macOS 14+", y: 323, size: 12, weight: .medium,
          color: navy.withAlphaComponent(0.72))
    NSGraphicsContext.restoreGraphicsState()
    let name = scale == 1 ? "install.png" : "install@2x.png"
    try rep.representation(using: .png, properties: [:])!.write(to: directory.appendingPathComponent(name))
}
