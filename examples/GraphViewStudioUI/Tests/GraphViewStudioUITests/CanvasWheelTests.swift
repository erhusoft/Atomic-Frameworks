import AppKit
import Testing
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif
@testable import GraphViewStudioUI

extension HostedCanvasTests {
    /// The scroll wheel over the canvases, with the events that AppKit sends to the app.
    @MainActor @Suite(.serialized)
    struct CanvasWheelTests {
        /// Only the main window is heard, and a test is not the active app.
        private final class MainWindow: NSWindow {
            override var isMainWindow: Bool { true }
            override var canBecomeKey: Bool { true }
        }

        private func host(_ view: some View) -> HostedCanvas {
            _ = NSApplication.shared
            let window = MainWindow(contentRect: NSRect(origin: .zero, size: HostedCanvas.size), styleMask: [.titled], backing: .buffered, defer: false)
            window.acceptsMouseMovedEvents = true
            let canvas = HostedCanvas(view, in: window)
            window.orderFrontRegardless()
            canvas.settle()
            return canvas
        }

        /// Turns the wheel with the pointer at `point`, from the top left corner of the canvas. The pointer has not moved
        /// before: the stroke itself says where it is.
        private func turn(_ lines: Int32, precise: Bool = false, command: Bool = false, at point: CGPoint,
                          in canvas: HostedCanvas) throws {
            let window = canvas.window
            let source = try #require(CGEvent(scrollWheelEvent2Source: nil, units: precise ? .pixel : .line, wheelCount: 1,
                                              wheel1: lines, wheel2: 0, wheel3: 0))
            if command { source.flags = .maskCommand }
            let content = try #require(window.contentView)
            // The window the event is for and the place in it, which the window server fills in.
            typealias SetWindowLocation = @convention(c) (CGEvent, CGPoint) -> Void
            let symbol = try #require(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGEventSetWindowLocation"))
            let titleBar = window.frame.height - content.frame.height
            try #require(titleBar > 0)
            unsafeBitCast(symbol, to: SetWindowLocation.self)(source, CGPoint(x: point.x, y: point.y + titleBar))
            source.setIntegerValueField(try #require(CGEventField(rawValue: 51)), value: Int64(window.windowNumber))
            let event = try #require(NSEvent(cgEvent: source))
            try #require(event.window === window)
            let place = content.convert(event.locationInWindow, from: nil)
            try #require(abs(place.x - point.x) < 1 && abs((content.isFlipped ? place.y : content.bounds.height - place.y) - point.y) < 1)
            NSApp.sendEvent(event)
            canvas.settle()
        }

        @Test func aMouseWheelZoomsTheGraphAroundThePointer() throws {
            let store = StudioWorkspaceStore(defaults: UserDefaults(suiteName: "wheel-\(UUID().uuidString)")!)
            store.loadBuiltInSample()
            store.mode = .global
            let canvas = host(GraphCanvasView(store: store))
            defer { canvas.close() }
            let pointer = CGPoint(x: 700, y: 250)
            try turn(3, at: pointer, in: canvas)
            #expect(store.zoom > 1.2)
            #expect(store.panX < 0 && store.panY > 0, "what is right of the center and above it stays under the pointer")
            let zoom = store.zoom
            try turn(-3, at: pointer, in: canvas)
            #expect(abs(store.zoom - 1) < 0.001 && store.zoom < zoom)
            #expect(abs(store.panX) < 0.01 && abs(store.panY) < 0.01)
            try turn(40, precise: true, at: pointer, in: canvas)
            #expect(abs(store.zoom - 1) < 0.001 && store.panY > 10, "a trackpad moves the graph")
            try turn(40, precise: true, command: true, at: pointer, in: canvas)
            #expect(store.zoom > 1.2, "and zooms it with ⌘")
        }

        @Test func aMouseWheelZoomsTheMemoryDiagram() throws {
            let store = StudioWorkspaceStore(defaults: UserDefaults(suiteName: "wheel-\(UUID().uuidString)")!)
            store.loadBuiltInSample()
            store.mode = .memory
            store.selectedNodeID = store.nodes.first?.id
            let canvas = host(MemoryGraphCanvasView(store: store))
            defer { canvas.close() }
            let pointer = CGPoint(x: 700, y: 650)
            try turn(2, at: pointer, in: canvas)
            #expect(store.zoom > 1.1)
        }

        @Test func aFlowScrollsWithTheWheelAndZoomsWithCommand() throws {
            let store = StudioWorkspaceStore(defaults: UserDefaults(suiteName: "wheel-\(UUID().uuidString)")!)
            store.newEmptyMap()
            store.mode = .flow
            #expect(store.dropFlowLibraryItem("screen.blank", at: CGPoint(x: 200, y: 200)))
            let canvas = host(FlowCanvasView(store: store))
            defer { canvas.close() }
            let pointer = CGPoint(x: 600, y: 400)
            try turn(2, at: pointer, in: canvas)
            #expect(store.zoom == 1)
            try turn(2, command: true, at: pointer, in: canvas)
            #expect(store.zoom > 1.1)
        }

        @Test func theWheelOverAPanelIsNotForTheCanvasBehindIt() throws {
            let store = StudioWorkspaceStore(defaults: UserDefaults(suiteName: "wheel-\(UUID().uuidString)")!)
            store.loadBuiltInSample()
            store.mode = .groups
            let canvas = host(GraphCanvasView(store: store))
            defer { canvas.close() }
            try turn(3, at: CGPoint(x: 80, y: 60), in: canvas)
            #expect(store.zoom == 1, "over the list of groups")
            try turn(3, at: CGPoint(x: 500, y: 400), in: canvas)
            #expect(store.zoom > 1.2, "over the graph")
        }
    }
}
