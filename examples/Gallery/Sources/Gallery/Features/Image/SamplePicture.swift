// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import AppKit

/// A picture drawn by the app, so the page looks the same on every Mac: a sun over two hills.
enum SamplePicture {
    /// 320 by 200 points.
    static let large = make(width: 320, height: 200)
    /// 32 by 20 points, to see how it is interpolated when it grows.
    static let small = make(width: 32, height: 20)

    private static func make(width: Int, height: Int) -> NSImage {
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
                                      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                      bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let w = Double(width), h = Double(height)
        NSGradient(starting: NSColor(red: 1, green: 0.72, blue: 0.45, alpha: 1),
                   ending: NSColor(red: 0.25, green: 0.5, blue: 0.9, alpha: 1))!
            .draw(in: NSRect(x: 0, y: 0, width: w, height: h), angle: 90)
        NSColor(red: 1, green: 0.93, blue: 0.6, alpha: 1).setFill()
        NSBezierPath(ovalIn: NSRect(x: w * 0.62, y: h * 0.5, width: h * 0.3, height: h * 0.3)).fill()
        hill(NSColor(red: 0.2, green: 0.45, blue: 0.4, alpha: 1), [(0, 0.3), (0.3, 0.62), (0.7, 0.2), (1, 0.42)], w, h)
        hill(NSColor(red: 0.1, green: 0.28, blue: 0.27, alpha: 1), [(0, 0.12), (0.45, 0.2), (0.8, 0.45), (1, 0.25)], w, h)
        NSGraphicsContext.restoreGraphicsState()
        let image = NSImage(size: NSSize(width: w, height: h))
        image.addRepresentation(bitmap)
        return image
    }

    private static func hill(_ color: NSColor, _ points: [(Double, Double)], _ w: Double, _ h: Double) {
        let path = NSBezierPath()
        path.move(to: .zero)
        for point in points { path.line(to: NSPoint(x: point.0 * w, y: point.1 * h)) }
        path.line(to: NSPoint(x: w, y: 0))
        path.close()
        color.setFill()
        path.fill()
    }
}
