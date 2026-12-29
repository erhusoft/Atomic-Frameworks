// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
import AppKit
#endif

#if USE_ATOMIC_UI && os(Windows)
import AtomicRender
@_spi(Host) import AtomicCore

/// The pixels of a rounded square, drawn by hand: red, green, blue and alpha of each, from the top.
private func roundedSquarePixels(width: Int, height: Int, radius: Int,
                                 red: UInt8, green: UInt8, blue: UInt8) -> [UInt8] {
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    for y in 0..<height {
        for x in 0..<width {
            let dx = min(x, width - 1 - x), dy = min(y, height - 1 - y)
            guard dx + dy >= radius else { continue }
            let index = (y * width + x) * 4
            pixels[index] = red
            pixels[index + 1] = green
            pixels[index + 2] = blue
            pixels[index + 3] = 255
        }
    }
    return pixels
}

/// The pixels of an arrow that points up, in black with alpha: what a template image holds.
private func arrowPixels(width: Int, height: Int) -> [UInt8] {
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    let middle = width / 2
    for y in 0..<height {
        let fromTop = min(y, height - 1 - y)
        let half = max(1, fromTop * middle / height + 1)
        for x in (middle - half)...(middle + half) where x >= 0 && x < width {
            let index = (y * width + x) * 4
            pixels[index + 3] = 255
        }
    }
    return pixels
}

/// The images of AtomicKit of the examples, made of pixels drawn by hand.
enum NativeImageSamples {
    static let square = { () -> AtomicKit.NSImage in
        AtomicKit.NSImage(pixels: roundedSquarePixels(width: 120, height: 90, radius: 18, red: 30, green: 115, blue: 235),
                pixelsWide: 120, pixelsHigh: 90, size: NSSize(width: 120, height: 90))
    }()
    static let arrow = { () -> AtomicKit.NSImage in
        let image = AtomicKit.NSImage(pixels: arrowPixels(width: 64, height: 64),
                            pixelsWide: 64, pixelsHigh: 64, size: NSSize(width: 32, height: 32))
        image.isTemplate = true
        return image
    }()
}

/// Shows the image that comes back from the data of another one (`NSImage(_ data:)`).
struct RoundTripImage: NSViewRepresentable {
    let original: AtomicKit.NSImage

    func makeNSView(context: Context) -> NSView {
        let data = _ImageData(RenderBitmap(native: original), width: original.size.width,
                              height: original.size.height, isTemplate: original.isTemplate)
        let back = AtomicKit.NSImage(data)
        return PixelsView(image: back)
    }

    func updateNSView(_ view: NSView, context: Context) {}
}

/// Draws the pixels of an image of AtomicKit with the context of the hosting view.
private final class PixelsView: NSView {
    let image: AtomicKit.NSImage?

    init(image: NSImage?) {
        self.image = image
        super.init(frame: CanvasRect(origin: CanvasPoint(x: 0, y: 0), size: image?.size ?? NSSize(width: 10, height: 10)))
    }

    override func draw(_ dirtyRect: CanvasRect) {
        guard let context = drawingContext, let image = image else { return }
        // The pixels of the image, drawn where they go: from the top, row by row.
        let wide = image.pixelsWide, high = image.pixelsHigh
        let scale = bounds.size.width / Double(wide)
        for y in 0..<high {
            for x in 0..<wide {
                let index = (y * wide + x) * 4
                let alpha = Double(image.pixels[index + 3]) / 255
                guard alpha > 0 else { continue }
                context.setFillColor(.init(red: Double(image.pixels[index]) / 255,
                                           green: Double(image.pixels[index + 1]) / 255,
                                           blue: Double(image.pixels[index + 2]) / 255, alpha: alpha))
                context.fill(.init(x: bounds.origin.x + Double(x) * scale, y: bounds.origin.y + Double(y) * scale,
                                   width: scale, height: scale))
            }
        }
    }
}
#endif

struct NativeImagesView: View {
    #if USE_ATOMIC_UI && os(Windows)
    @State private var rendered: NSImage?

    private func render() {
        let renderer = ImageRenderer(content: VStack(spacing: 6) {
            Text("Rendered").font(.headline)
            HStack(spacing: 8) {
                Circle().fill(Color.orange).frame(width: 28, height: 28)
                Text("offscreen").foregroundColor(.secondary)
            }
        }
        .frame(width: 160, height: 90)
        .background(Color.blue.cornerRadius(10)))
        renderer.scale = 2
        rendered = renderer.nsImage
    }
    #endif

    var body: some View {
        #if USE_ATOMIC_UI && os(Windows)
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("Image(nsImage:) of an image made of pixels") {
                Image(nsImage: NativeImageSamples.square)
                    .frame(width: 120, height: 90)
                Text("The pixels of AtomicKit, drawn by Direct2D.").foregroundColor(.secondary)
            }
            ControlExample("A template image drawn in the foreground color") {
                HStack(spacing: 16) {
                    Image(nsImage: NativeImageSamples.arrow)
                        .frame(width: 32, height: 32)
                        .foregroundColor(.orange)
                    Image(nsImage: NativeImageSamples.arrow)
                        .frame(width: 32, height: 32)
                        .foregroundColor(.teal)
                    Image(nsImage: NativeImageSamples.arrow)
                        .frame(width: 32, height: 32)
                }
                Text("Only the shape counts: the two first take the color; the last is black.").foregroundColor(.secondary)
            }
            ControlExample("NSImage(_ data:) hands the image back") {
                RoundTripImage(original: NativeImageSamples.square)
                    .frame(width: 120, height: 90)
                Text("The same pixels, through _ImageData and back.").foregroundColor(.secondary)
            }
            ControlExample("ShareLink offers to copy or open") {
                ShareLink(item: URL(string: "https://atomicui.dev")!)
                ShareLink("Share the text", item: "Hello from AtomicUI on Windows")
                Text("The menu offers to copy what is shared, and to open the address.").foregroundColor(.secondary)
            }
            ControlExample("ImageRenderer draws a view into an image") {
                if let rendered {
                    Image(nsImage: rendered)
                        .frame(width: 160, height: 90)
                } else {
                    Button("Render a view") { render() }
                }
                Text("The views drawn offscreen, out of the window.").foregroundColor(.secondary)
            }
        }
        .onAppear { render() }
        #else
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("Images of the platform shown by the views") {
                Text("This page shows what the bridge of Windows does with images of AtomicKit.")
                    .foregroundColor(.secondary)
            }
        }
        #endif
    }
}
