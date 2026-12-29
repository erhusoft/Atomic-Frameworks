import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// What a canvas remembers of its input between updates.
@MainActor
private final class Tracking {
    let monitor = WheelMonitor()
    var pointer: CGPoint?
    /// Where the canvas is in the window.
    var frame = CGRect.zero
    var magnification = 1.0
    var wheel: (WheelStroke, CGPoint) -> Bool = { _, _ in false }
}

/// The panels that lie over the canvases: the wheel over one of them scrolls its list, and is not for the canvas.
@MainActor
private enum CanvasPanels {
    /// Where a panel is in its window, while the panel lives.
    final class Place {
        var frame = CGRect.zero
    }

    private struct Entry {
        weak var place: Place?
    }

    private static var entries: [Entry] = []

    static func add(_ place: Place) {
        entries.removeAll { $0.place == nil || $0.place === place }
        entries.append(Entry(place: place))
    }

    static func remove(_ place: Place) { entries.removeAll { $0.place === place } }

    static func cover(_ point: CGPoint) -> Bool { entries.contains { $0.place?.frame.contains(point) == true } }
}

/// The frame of a view in its window.
private func place(of proxy: GeometryProxy) -> CGRect {
    let frame = proxy.frame(in: .global)
    return CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height)
}

@MainActor
private struct CanvasPanel<Content: View>: View {
    let content: Content
    @State private var panel = CanvasPanels.Place()

    var body: some View {
        content
            .onGeometryChange(for: CGRect.self) { place(of: $0) } action: { panel.frame = $0 }
            .onAppear { CanvasPanels.add(panel) }
            .onDisappear { CanvasPanels.remove(panel) }
    }
}

/// The pointer, the scroll wheel and the pinches over a canvas, with the point of the canvas they are over.
@MainActor
private struct CanvasInput<Content: View>: View {
    let content: Content
    let wheel: (WheelStroke, CGPoint) -> Bool
    let pinch: (Double, CGPoint) -> Void
    let hover: ((CGPoint?) -> Void)?
    @State private var tracking = Tracking()

    var body: some View {
        // The monitor outlives each update of the view, and has to call what the last one gave.
        tracking.wheel = wheel
        return content
            .onContinuousHover { phase in
                switch phase {
                case .active(let point): tracking.pointer = point
                case .ended: tracking.pointer = nil
                }
                hover?(tracking.pointer)
            }
            .simultaneousGesture(MagnificationGesture()
                .onChanged { value in
                    let value = max(0.01, Double(value))
                    if let pointer = tracking.pointer { pinch(value / tracking.magnification, pointer) }
                    tracking.magnification = value
                }
                .onEnded { _ in tracking.magnification = 1 })
            .onGeometryChange(for: CGRect.self) { place(of: $0) } action: { tracking.frame = $0 }
            .onAppear {
                tracking.monitor.start { [weak tracking] stroke in
                    // The stroke says where it is: the canvas may not have heard the pointer yet, as when it comes to
                    // be under one that does not move.
                    guard let tracking, tracking.frame.contains(stroke.location),
                          !CanvasPanels.cover(stroke.location)
                    else { return false }
                    return tracking.wheel(stroke, CGPoint(x: stroke.location.x - tracking.frame.minX,
                                                          y: stroke.location.y - tracking.frame.minY))
                }
            }
            .onDisappear { tracking.monitor.stop() }
    }
}

@MainActor
extension View {
    /// - Parameters:
    ///   - wheel: Takes a stroke of the scroll wheel, or says that it does not.
    ///   - pinch: Zooms by a factor around a point.
    ///   - hover: Hears where the pointer is, or that it left.
    func canvasInput(wheel: @escaping (WheelStroke, CGPoint) -> Bool, pinch: @escaping (Double, CGPoint) -> Void,
                     hover: ((CGPoint?) -> Void)? = nil) -> some View {
        CanvasInput(content: self, wheel: wheel, pinch: pinch, hover: hover)
    }

    /// Keeps the scroll wheel over this panel from the canvas it lies over.
    func canvasPanel() -> some View { CanvasPanel(content: self) }
}

/// A diagram larger than its window: it scrolls, zooms around the pointer with ⌘ and the wheel or a pinch, and moves
/// when its background is dragged.
@MainActor
struct ZoomingScrollView<Content: View>: View {
    @Binding var zoom: Double
    let range: ClosedRange<Double>
    /// The point of the content that stays put as it grows: its margins do not.
    var fixedPoint = CGPoint.zero
    @ViewBuilder let content: (CanvasScroller) -> Content
    @State private var scroller = CanvasScroller()

    var body: some View {
        ScrollingContent(zoom: $zoom, range: range, fixedPoint: fixedPoint, scroller: scroller, content: content(scroller))
    }
}

/// What a ``ZoomingScrollView`` shows. It has the position, so that the content is not made again each time it moves.
@MainActor
private struct ScrollingContent<Content: View>: View {
    @Binding var zoom: Double
    let range: ClosedRange<Double>
    let fixedPoint: CGPoint
    let scroller: CanvasScroller
    let content: Content
    @State private var position = ScrollPosition()

    var body: some View {
        ScrollView([.horizontal, .vertical]) { content }
            .scrollPosition($position)
            .onScrollGeometryChange(for: CGRect.self) { CGRect(origin: $0.contentOffset, size: $0.containerSize) }
                action: { _, visible in scroller.visible = visible }
            .onAppear { scroller.move = { position.scrollTo(point: $0) } }
            .canvasInput(wheel: { stroke, point in
                guard stroke.command else { return false }
                zoom(by: stroke.zoomFactor, around: point)
                return true
            }, pinch: zoom)
    }

    private func zoom(by factor: Double, around point: CGPoint) {
        let next = min(max(zoom * factor, range.lowerBound), range.upperBound)
        let ratio = next / zoom
        guard ratio != 1 else { return }
        zoom = next
        scroller.zoom(by: ratio, around: point, fixedPoint: fixedPoint)
    }
}

/// Where a ``ZoomingScrollView`` is scrolled to.
@MainActor
final class CanvasScroller {
    /// The part of the content that shows.
    fileprivate(set) var visible = CGRect.zero
    fileprivate var move: (CGPoint) -> Void = { _ in }
    private var dragStart: CGPoint?

    init(visible: CGRect = .zero) { self.visible = visible }

    func zoom(by ratio: Double, around point: CGPoint, fixedPoint: CGPoint) {
        scroll(to: CGPoint(x: (visible.minX + point.x - fixedPoint.x) * ratio + fixedPoint.x - point.x,
                           y: (visible.minY + point.y - fixedPoint.y) * ratio + fixedPoint.y - point.y))
    }

    private func scroll(to point: CGPoint) {
        visible.origin = CGPoint(x: max(0, point.x), y: max(0, point.y))
        move(visible.origin)
    }

    /// Scrolls as little as it takes for `frame` to show whole.
    func reveal(_ frame: CGRect) {
        guard visible.width > 0, !visible.contains(frame) else { return }
        scroll(to: CGPoint(x: min(frame.minX - 12, max(visible.minX, frame.maxX + 12 - visible.width)),
                           y: min(frame.minY - 12, max(visible.minY, frame.maxY + 12 - visible.height))))
    }

    /// Drags the diagram as a hand would. The translation is of the window, as the content moves under the pointer.
    func drag(when isAllowed: @escaping () -> Bool = { true }) -> some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .global)
            .onChanged { value in
                guard isAllowed() else { return }
                let start = self.dragStart ?? CGPoint(x: self.visible.minX + value.translation.width,
                                                      y: self.visible.minY + value.translation.height)
                self.dragStart = start
                self.scroll(to: CGPoint(x: start.x - value.translation.width, y: start.y - value.translation.height))
            }
            .onEnded { _ in self.dragStart = nil }
    }
}
