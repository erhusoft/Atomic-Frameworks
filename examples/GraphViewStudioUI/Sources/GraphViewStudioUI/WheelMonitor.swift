// AppKit alone, in a file of its own: AtomicUI has its own types with some of these names.
import AppKit

/// A turn of the mouse wheel, or a stretch of a scroll on a trackpad.
struct WheelStroke {
    let deltaX: Double
    let deltaY: Double
    /// Whether it comes from a trackpad, or another device that scrolls by points and not by lines.
    let isPrecise: Bool
    let command: Bool
    /// Where the pointer is, from the top left corner of the window with its title bar, as the global space counts.
    let location: CGPoint

    /// How much it zooms. A fast wheel sends many lines at once, which would jump too far.
    var zoomFactor: Double {
        isPrecise ? exp(min(60, max(-60, deltaY)) * 0.01) : pow(1.08, min(5, max(-5, deltaY)))
    }
}

/// Hears the scroll wheel over a canvas: SwiftUI has no gesture for it.
@MainActor
final class WheelMonitor {
    // Written in the main actor alone, and read by the deinitializer once nobody else can.
    nonisolated(unsafe) private var token: Any?

    deinit {
        if let token { NSEvent.removeMonitor(token) }
    }

    /// Starts to send the strokes in the main window to `handler`, which says whether it took each; the others go on to
    /// the scroll view they are over.
    func start(_ handler: @escaping @MainActor (WheelStroke) -> Bool) {
        stop()
        token = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            let taken = MainActor.assumeIsolated {
                // Popovers and sheets have windows of their own.
                guard let window = event.window, window.isMainWindow, window.attachedSheet == nil else { return false }
                let point = event.locationInWindow
                return handler(WheelStroke(deltaX: event.scrollingDeltaX, deltaY: event.scrollingDeltaY,
                                           isPrecise: event.hasPreciseScrollingDeltas,
                                           command: event.modifierFlags.contains(.command),
                                           location: CGPoint(x: point.x, y: window.frame.height - point.y)))
            }
            return taken ? nil : event
        }
    }

    func stop() {
        if let token { NSEvent.removeMonitor(token) }
        token = nil
    }
}

/// The modifier keys held down now, for a gesture that means something else with them.
@MainActor
enum HeldKeys {
    static var command: Bool { NSEvent.modifierFlags.contains(.command) }
    static var shift: Bool { NSEvent.modifierFlags.contains(.shift) }
}
