import AppKit
import Observation
import Testing
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// The tests that open a window with a canvas, one at a time: every canvas hears the wheel, and a test that waits lets
/// others run meanwhile.
@Suite(.serialized)
enum HostedCanvasTests {}

/// A window with a canvas in it.
@MainActor
final class HostedCanvas {
    @MainActor @Observable
    final class Stage {
        var isShown = true
    }

    struct Scene<Content: View>: View {
        let stage: Stage
        let content: Content

        var body: some View {
            ZStack {
                if stage.isShown { content }
            }
            .frame(width: HostedCanvas.size.width, height: HostedCanvas.size.height)
        }
    }

    static let size = CGSize(width: 1000, height: 700)
    let window: NSWindow
    private let stage = Stage()

    init(_ view: some View, in window: NSWindow) {
        self.window = window
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Scene(stage: stage, content: view))
    }

    /// Takes the canvas away before it closes the window: closing it does not make its views disappear, and the canvas
    /// would go on hearing the wheel in the next test.
    func close() {
        stage.isShown = false
        settle()
        window.close()
    }

    func settle() {
        for _ in 0..<5 {
            // The test holds the main queue, where the redraw that a change asks for would wait.
            window.contentView?.needsLayout = true
            window.contentView?.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
    }
}
