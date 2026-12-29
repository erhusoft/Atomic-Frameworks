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
// The views of AtomicKit have their own geometry: the types the representables use are theirs.
typealias CanvasRect = AtomicKit.NSRect
typealias CanvasPoint = AtomicKit.NSPoint
#else
typealias CanvasRect = NSRect
typealias CanvasPoint = NSPoint
#endif

// The view that the representable hosts: with AtomicUI on Windows it is a view of AtomicKit, which draws with the
// context the hosting view gives it and takes the clicks that are forwarded to it; with SwiftUI it is an AppKit view.
final class CounterCanvas: NSView {
    var title = "Clicks"
    var count = 0 {
        didSet { needsDisplay = true }
    }
    var onChange: ((Int) -> Void)?

    override func draw(_ dirtyRect: CanvasRect) {
        #if os(macOS)
        NSColor(calibratedRed: 0.2, green: 0.45, blue: 0.95, alpha: 1).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 12, yRadius: 12).fill()
        NSAttributedString(string: "\(title): \(count)", attributes: [
            .foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 16),
        ]).draw(at: NSPoint(x: 16, y: bounds.midY - 10))
        #else
        guard let context = drawingContext else { return }
        context.setFillColor(.init(red: 0.2, green: 0.45, blue: 0.95, alpha: 1))
        context.fillRoundedRect(in: .init(x: 8, y: 8, width: bounds.size.width - 16, height: bounds.size.height - 16),
                                cornerRadius: 12)
        context.setFillColor(.init(red: 1, green: 1, blue: 1, alpha: 1))
        context.showTextAtPoint(x: 16, y: bounds.size.height / 2 - 8, text: "\(title): \(count)", fontSize: 16)
        #endif
    }

    #if os(Windows)
    override func cursorStyle(at point: CanvasPoint) -> NSCursorStyle { .pointingHand }
    #endif

    override func mouseDown(with event: NSEvent) {
        count += 1
        onChange?(count)
    }
}

final class CanvasController: NSViewController {
    let canvas = CounterCanvas(frame: CanvasRect(x: 0, y: 0, width: 300, height: 80))

    override func loadView() {
        canvas.title = "Controller clicks"
        view = canvas
    }
}

struct CounterRepresentable: NSViewRepresentable {
    @Binding var count: Int

    func makeNSView(context: Context) -> CounterCanvas {
        let view = CounterCanvas(frame: CanvasRect(x: 0, y: 0, width: 300, height: 120))
        view.onChange = { count = $0 }
        return view
    }

    func updateNSView(_ view: CounterCanvas, context: Context) {
        view.count = count
        view.onChange = { count = $0 }
    }
}

struct ControllerRepresentable: NSViewControllerRepresentable {
    @Binding var count: Int

    func makeNSViewController(context: Context) -> CanvasController {
        let controller = CanvasController()
        controller.canvas.onChange = { count = $0 }
        return controller
    }

    func updateNSViewController(_ controller: CanvasController, context: Context) {
        controller.canvas.count = count
        controller.canvas.onChange = { count = $0 }
    }
}

struct PlatformViewsView: View {
    @State private var canvasCount = 0
    @State private var controllerCount = 0
    @State private var overlayCount = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A native view hosted in the views, drawing and taking clicks") {
                CounterRepresentable(count: $canvasCount)
                    .frame(width: 300, height: 120)
                Text("Clicks the views know of: \(canvasCount)").foregroundColor(.secondary)
            }
            ControlExample("A native view controller hosted in the views") {
                ControllerRepresentable(count: $controllerCount)
                    .frame(width: 300, height: 80)
                Text("Clicks the views know of: \(controllerCount)").foregroundColor(.secondary)
            }
            ControlExample("A pointer style of an image") {
                Rectangle().fill(Color.cyan.opacity(0.15))
                    .frame(width: 260, height: 70)
                    .overlay { Text("Hover me: the pointer becomes a star").foregroundColor(.secondary) }
                    .pointerStyle(.image(Image(systemName: "star.fill"), hotSpot: .center))
                Text("The views drawn offscreen make the picture of the pointer.").foregroundColor(.secondary)
            }
            ControlExample("SwiftUI drawn in front of the hosted view") {
                ZStack {
                    CounterRepresentable(count: $overlayCount)
                        .frame(width: 300, height: 90)
                    Text("SwiftUI text in front").font(.headline)
                }
                Text("The text is drawn over what the native view draws.").foregroundColor(.secondary)
            }
        }
    }
}
