import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif
import ImageIO

private struct CanvasExportError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

extension StudioWorkspaceStore {
    /// Writes the canvas as it looks when fitted in a 1600×1000 frame, at twice the resolution.
    func exportCanvasPNG(to url: URL) throws {
        guard hasOpenedProject else {
            throw CanvasExportError(message: "Create or open a map before exporting its canvas.")
        }
        let saved = (zoom, panX, panY)
        zoom = 1
        panX = 0
        panY = 0
        isExportingCanvas = true
        let renderer = ImageRenderer(content: GraphCanvasView(store: self).frame(width: 1600, height: 1000))
        renderer.scale = 2
        let image = renderer.cgImage
        (zoom, panX, panY) = saved
        isExportingCanvas = false
        let data = NSMutableData()
        guard let image, let destination = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else {
            throw CanvasExportError(message: "Could not draw the canvas as an image.")
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw CanvasExportError(message: "Could not encode the canvas as a PNG image.")
        }
        try (data as Data).write(to: url, options: .atomic)
    }
}
