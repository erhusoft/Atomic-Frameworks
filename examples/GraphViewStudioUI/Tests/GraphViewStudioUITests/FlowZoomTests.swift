import AppKit
import Testing
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif
@testable import GraphViewStudioUI

extension HostedCanvasTests {
    /// The diagram takes the pointer where it shows its cards, while it zooms and once the zoom rests.
    @MainActor @Suite(.serialized)
    final class FlowZoomTests {
        private var pressed: NSView?

        enum Moment: CaseIterable { case zooming, atRest }

        private final class MainWindow: NSWindow {
            override var isMainWindow: Bool { true }
            override var isKeyWindow: Bool { true }
            override var canBecomeKey: Bool { true }
        }

        private struct Stage {
            let store: StudioWorkspaceStore, canvas: HostedCanvas, card: String, frame: CGRect, origin: CGPoint
            /// How far the diagram is from the top of the window.
            var header: CGFloat = 0

            @MainActor func place(_ point: CGPoint, zoom: Double) -> CGPoint {
                let zoom = 0.72 * zoom
                return CGPoint(x: 12 + (point.x - origin.x) * zoom, y: header + 84 + (point.y - origin.y) * zoom)
            }
        }

        /// Lets go of the main thread, where the redraws and the tasks of the views run.
        private func wait(_ seconds: Double) async throws { try await Task.sleep(for: .seconds(seconds)) }

        private func send(_ type: NSEvent.EventType, at point: CGPoint, in canvas: HostedCanvas) throws {
            let window = canvas.window, content = try #require(window.contentView)
            let place = content.convert(CGPoint(x: point.x, y: content.isFlipped ? point.y : content.bounds.height - point.y), to: nil)
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: place, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1))
            // Straight to the view: a window of an app that is not the active one keeps the first click for itself.
            if type == .leftMouseDown { pressed = content.hitTest(content.superview?.convert(place, from: nil) ?? place) }
            let view = try #require(pressed)
            switch type {
            case .leftMouseDown: view.mouseDown(with: event)
            case .leftMouseDragged: view.mouseDragged(with: event)
            default: view.mouseUp(with: event)
            }
        }

        private func click(_ point: CGPoint, in stage: Stage) async throws -> Bool {
            stage.store.deselectFlow()
            try send(.leftMouseDown, at: point, in: stage.canvas)
            try send(.leftMouseUp, at: point, in: stage.canvas)
            try await wait(0.01)
            return stage.store.flowSelectedScreen == stage.card
        }

        private func stage() async throws -> Stage {
            _ = NSApplication.shared
            let store = StudioWorkspaceStore(defaults: UserDefaults(suiteName: "flow-zoom-\(UUID().uuidString)")!)
            store.newEmptyMap()
            store.mode = .flow
            #expect(store.dropFlowLibraryItem("screen.blank", at: CGPoint(x: 300, y: 200)))
            let card = try #require(store.flowSelectedScreen)
            #expect(store.dropFlowLibraryItem("screen.blank", at: CGPoint(x: 2600, y: 1700)))
            store.deselectFlow()
            store.flowRevealedScreen = nil
            let window = MainWindow(contentRect: NSRect(origin: .zero, size: HostedCanvas.size), styleMask: [.titled], backing: .buffered, defer: false)
            let canvas = HostedCanvas(FlowCanvasView(store: store), in: window)
            window.orderFrontRegardless()
            canvas.settle()
            let frame = try #require(store.userFlow.screens.first { $0.id == card }).frame
            var stage = Stage(store: store, canvas: canvas, card: card, frame: frame, origin: store.userFlow.origin)
            // The first row of the window where a click takes the card says how tall the header is.
            let top = stage.place(CGPoint(x: frame.midX, y: frame.minY), zoom: 1)
            var y = top.y + 20
            while try await !click(CGPoint(x: top.x, y: y), in: stage) {
                y += 1
                try #require(y < top.y + 90)
            }
            stage.header = y - top.y
            store.deselectFlow()
            canvas.settle()
            return stage
        }

        /// The zoom changes as the bar changes it, and the test goes on in the moment it asks for.
        private func zoom(_ stage: Stage, to zoom: Double, _ moment: Moment) async throws {
            if moment == .zooming {
                stage.store.zoom = zoom
                try await wait(0.03)
            } else {
                stage.store.zoom = zoom
                stage.canvas.settle()
                try await wait(0.4)
                stage.canvas.settle()
            }
        }

        @Test(arguments: Moment.allCases, [0.7, 1.4])
        func aCardIsTakenWhereItShows(_ moment: Moment, _ zoom: Double) async throws {
            let stage = try await stage()
            defer { stage.canvas.close() }
            for (x, inside) in [(stage.frame.minX + 8, true), (stage.frame.maxX - 8, true), (stage.frame.minX - 8, false), (stage.frame.maxX + 8, false)] {
                // A new change each time, so that the zoom does not come to rest between the clicks.
                if moment == .zooming { try await self.zoom(stage, to: 1, .zooming) }
                if moment == .zooming || stage.store.zoom != zoom { try await self.zoom(stage, to: zoom, moment) }
                #expect(try await click(stage.place(CGPoint(x: x, y: stage.frame.minY + 20), zoom: zoom), in: stage) == inside, "\(x)")
            }
        }

        @Test func aNewScreenLeavesTheOthersToThePointer() async throws {
            var stage = try await stage()
            defer { stage.canvas.close() }
            // It comes after two screens that are still empty.
            #expect(stage.store.dropFlowLibraryItem("screen.blank", at: CGPoint(x: 800, y: 200)))
            let card = try #require(stage.store.flowSelectedScreen)
            stage = Stage(store: stage.store, canvas: stage.canvas, card: card,
                          frame: try #require(stage.store.userFlow.screens.first { $0.id == card }).frame,
                          origin: stage.store.userFlow.origin, header: stage.header)
            stage.store.flowRevealedScreen = nil
            stage.store.deselectFlow()
            stage.canvas.settle()
            #expect(try await click(stage.place(CGPoint(x: stage.frame.midX, y: stage.frame.minY + 20), zoom: 1), in: stage))
        }

        @Test(arguments: Moment.allCases, [0.7, 1.4])
        func aCardFollowsThePointer(_ moment: Moment, _ zoom: Double) async throws {
            let stage = try await stage()
            defer { stage.canvas.close() }
            try await self.zoom(stage, to: zoom, moment)
            let from = stage.place(CGPoint(x: stage.frame.midX, y: stage.frame.minY + 20), zoom: zoom)
            try send(.leftMouseDown, at: from, in: stage.canvas)
            for step in 1...6 {
                try send(.leftMouseDragged, at: CGPoint(x: from.x + 12 * Double(step), y: from.y + 6 * Double(step)), in: stage.canvas)
                try await wait(0.01)
            }
            try send(.leftMouseUp, at: CGPoint(x: from.x + 72, y: from.y + 36), in: stage.canvas)
            stage.canvas.settle()
            let now = try #require(stage.store.userFlow.screens.first { $0.id == stage.card }).frame
            #expect(abs(now.minX - stage.frame.minX - 72 / (0.72 * zoom)) < 1.5, "\(now.minX - stage.frame.minX)")
            #expect(abs(now.minY - stage.frame.minY - 36 / (0.72 * zoom)) < 1.5, "\(now.minY - stage.frame.minY)")
        }

        @Test(arguments: Moment.allCases)
        func theWheelZoomsAroundThePointer(_ moment: Moment) async throws {
            let stage = try await stage()
            defer { stage.canvas.close() }
            let content = try #require(stage.canvas.window.contentView)
            for (x, inside) in [(stage.frame.maxX - 4, true), (stage.frame.maxX + 4, false)] {
                stage.store.resetViewport()
                stage.canvas.settle()
                try await wait(0.4)
                let pointer = stage.place(CGPoint(x: x, y: stage.frame.minY + 20), zoom: 1)
                #expect(try await click(pointer, in: stage) == inside, "before \(x)")
                for _ in 0..<4 {
                    let source = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: 1, wheel2: 0, wheel3: 0))
                    source.flags = .maskCommand
                    typealias SetWindowLocation = @convention(c) (CGEvent, CGPoint) -> Void
                    let symbol = try #require(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGEventSetWindowLocation"))
                    let titleBar = stage.canvas.window.frame.height - content.frame.height
                    unsafeBitCast(symbol, to: SetWindowLocation.self)(source, CGPoint(x: pointer.x, y: pointer.y + titleBar))
                    source.setIntegerValueField(try #require(CGEventField(rawValue: 51)), value: Int64(stage.canvas.window.windowNumber))
                    NSApp.sendEvent(try #require(NSEvent(cgEvent: source)))
                    try await wait(0.03)
                }
                #expect(stage.store.zoom > 1.1)
                if moment == .atRest { try await wait(0.4); stage.canvas.settle() }
                #expect(try await click(pointer, in: stage) == inside, "after \(x), zoom \(stage.store.zoom)")
            }
        }
    }
}
