// Draws the app icon and writes Resources/AppIcon.icns. Run it after changing the drawing:
//   swift scripts/make-icon.swift
import AppKit

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
        blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

/// macOS icon shape: a superellipse inside a 1024 pt canvas.
let body: CGPath = {
    let path = CGMutablePath()
    let points = (0..<360).map { step -> CGPoint in
        let angle = 2 * CGFloat.pi * CGFloat(step) / 360
        func axis(_ value: CGFloat) -> CGFloat { 512 + 412 * copysign(pow(abs(value), 0.4), value) }
        return CGPoint(x: axis(cos(angle)), y: axis(sin(angle)))
    }
    path.addLines(between: points)
    path.closeSubpath()
    return path
}()

func gradient(_ context: CGContext, _ path: CGPath, _ top: CGColor, _ bottom: CGColor) {
    let box = path.boundingBox
    context.saveGState()
    context.addPath(path)
    context.clip()
    let colors = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [top, bottom] as CFArray, locations: nil)!
    context.drawLinearGradient(
        colors, start: CGPoint(x: 0, y: box.minY), end: CGPoint(x: 0, y: box.maxY), options: [])
    context.restoreGState()
}

func render(pixels: Int) -> Data {
    let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(pixels) / 1024
    // Top-left origin, like the rest of Cuadra.
    context.translateBy(x: 0, y: CGFloat(pixels))
    context.scaleBy(x: scale, y: -scale)

    context.saveGState()
    // Shadows ignore the current transform, so they are given in pixels with y pointing up.
    context.setShadow(offset: CGSize(width: 0, height: -12 * scale), blur: 28 * scale, color: color(0, 0.3))
    context.addPath(body)
    context.setFillColor(color(0x0c2a31))
    context.fillPath()
    context.restoreGState()
    gradient(context, body, color(0x1d4d57), color(0x0c2a31))

    func zone(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGPath {
        CGPath(
            roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerWidth: 56, cornerHeight: 56,
            transform: nil)
    }
    // Small sizes need more contrast to keep the zones apart.
    context.setFillColor(color(0xffffff, pixels <= 32 ? 0.3 : 0.17))
    context.addPath(zone(212, 212, 340, 600))
    context.addPath(zone(592, 532, 220, 280))
    context.fillPath()
    gradient(context, zone(592, 212, 220, 280), color(0xff8a66), color(0xf4512c))

    let image = NSBitmapImageRep(cgImage: context.makeImage()!)
    return image.representation(using: .png, properties: [:])!
}

let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let set = FileManager.default.temporaryDirectory.appending(path: "Cuadra-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: set) }
for points in [16, 32, 128, 256, 512] {
    try render(pixels: points).write(to: set.appending(path: "icon_\(points)x\(points).png"))
    try render(pixels: points * 2).write(to: set.appending(path: "icon_\(points)x\(points)@2x.png"))
}
let output = root.appending(path: "Resources/AppIcon.icns")
let iconutil = Process()
iconutil.executableURL = URL(filePath: "/usr/bin/iconutil")
iconutil.arguments = ["--convert", "icns", "--output", output.path, set.path]
try iconutil.run()
iconutil.waitUntilExit()
print(iconutil.terminationStatus == 0 ? "Wrote \(output.path)" : "iconutil failed")
