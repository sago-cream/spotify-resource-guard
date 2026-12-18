import AppKit

for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let factor = CGFloat(pixels) / 1024
        NSGraphicsContext.current!.cgContext.scaleBy(x: factor, y: factor)
        let plate = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 188, yRadius: 188)
        NSGradient(starting: NSColor(srgbRed: 0.04, green: 0.10, blue: 0.16, alpha: 1),
                   ending: NSColor(srgbRed: 0.10, green: 0.28, blue: 0.29, alpha: 1))!.draw(in: plate, angle: 75)
        let shield = NSBezierPath()
        shield.move(to: CGPoint(x: 512, y: 807))
        shield.line(to: CGPoint(x: 762, y: 715))
        shield.curve(to: CGPoint(x: 512, y: 219), controlPoint1: CGPoint(x: 776, y: 445), controlPoint2: CGPoint(x: 710, y: 318))
        shield.curve(to: CGPoint(x: 262, y: 715), controlPoint1: CGPoint(x: 314, y: 318), controlPoint2: CGPoint(x: 248, y: 445))
        shield.close()
        shield.lineJoinStyle = .round
        shield.lineWidth = 52
        NSColor(srgbRed: 0.36, green: 1, blue: 0.73, alpha: 1).setStroke()
        shield.stroke()
        NSColor.white.setFill()
        for (i, h) in [88, 184, 262, 162, 88].enumerated() {
            NSBezierPath(roundedRect: NSRect(x: 354 + i * 68, y: 538 - h/2, width: 44, height: h), xRadius: 22, yRadius: 22).fill()
        }
        NSGraphicsContext.current = nil
        let suffix = scale == 2 ? "@2x" : ""
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "build/Guard.iconset/icon_\(size)x\(size)\(suffix).png"))
    }
}
