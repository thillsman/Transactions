// Created by Tyler Hillsman on 12/02/26.
// Original opposing-arrow artwork, drawn with AppKit; no SF Symbol artwork is embedded in the app icon.
import AppKit
import Foundation

let root = URL(filePath: CommandLine.arguments.dropFirst().first ?? FileManager.default.currentDirectoryPath)
let iconset = root.appending(path: ".build/Transactions.iconset", directoryHint: .isDirectory)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
func draw(size: Int) throws -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x: Double(size) / 1024, y: Double(size) / 1024)
    let rect = NSRect(x: 96, y: 96, width: 832, height: 832)
    let background = NSBezierPath(roundedRect: rect, xRadius: 188, yRadius: 188)
    let shadow = NSShadow(); shadow.shadowColor = .black.withAlphaComponent(0.2); shadow.shadowBlurRadius = 25; shadow.shadowOffset = NSSize(width: 0, height: -14)
    shadow.set()
    NSGradient(starting: NSColor(srgbRed: 0.25, green: 0.24, blue: 0.72, alpha: 1), ending: NSColor(srgbRed: 0.47, green: 0.44, blue: 0.96, alpha: 1))!.draw(in: background, angle: 90)
    NSShadow().set()
    func arrow(y: Double, forward: Bool) {
        let path = NSBezierPath()
        let points: [NSPoint] = forward
            ? [NSPoint(x: 290, y: y), NSPoint(x: 734, y: y), NSPoint(x: 626, y: y + 108)]
            : [NSPoint(x: 734, y: y), NSPoint(x: 290, y: y), NSPoint(x: 398, y: y + 108)]
        path.move(to: points[0]); path.line(to: points[1]); path.line(to: points[2])
        path.move(to: points[1]); path.line(to: NSPoint(x: points[2].x, y: y - 108))
        path.lineWidth = 76; path.lineCapStyle = .round; path.lineJoinStyle = .round
        NSColor.white.withAlphaComponent(forward ? 1 : 0.82).setStroke(); path.stroke()
    }
    arrow(y: 650, forward: true); arrow(y: 374, forward: false)
    NSGraphicsContext.restoreGraphicsState()
    return (bitmap.converting(to: .sRGB, renderingIntent: .default) ?? bitmap).representation(using: .png, properties: [:])!
}
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let suffix = scale == 1 ? "" : "@2x"
        try draw(size: points * scale).write(to: iconset.appending(path: "icon_\(points)x\(points)\(suffix).png"))
    }
}
try draw(size: 1024).write(to: root.appending(path: "Resources/Transactions.png"))
