import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

@MainActor
struct MinimapOverlayView: View {
    @Bindable var store: StudioWorkspaceStore
    let canvasSize: CGSize

    nonisolated private static let mapWidth: Double = 176
    nonisolated private static let mapHeight: Double = 116

    var body: some View {
        let nodes = store.visibleNodes
        let selectedID = store.selectedNodeID
        let zoom = store.zoom
        let panX = store.panX
        let panY = store.panY
        let isDark = store.isDarkMode
        let bounds = Self.worldBounds(for: nodes)

        Canvas { context, size in
            context.clip(to: Path(CGRect(origin: .zero, size: size)))
            let scaleX = Double(size.width - 16) / max(1, bounds.width)
            let scaleY = Double(size.height - 16) / max(1, bounds.height)
            let scale = min(scaleX, scaleY)

            func mapPoint(_ x: Double, _ y: Double) -> CGPoint {
                CGPoint(
                    x: 8 + (x - bounds.minX) * scale,
                    y: 8 + (y - bounds.minY) * scale
                )
            }

            for node in nodes {
                let pt = mapPoint(node.x, node.y)
                let dot = CGRect(x: pt.x - 2.5, y: pt.y - 2.5, width: 5, height: 5)
                let color = node.id == selectedID ? Color.blue : node.color.uiColor.opacity(0.85)
                context.fill(Path(ellipseIn: dot), with: .color(color))
            }

            // Viewport indicator rectangle
            let viewMinX = -panX / zoom
            let viewMinY = -panY / zoom
            let viewW = Double(canvasSize.width) / zoom
            let viewH = Double(canvasSize.height) / zoom
            let tl = mapPoint(viewMinX, viewMinY)
            let vpRect = CGRect(x: tl.x, y: tl.y, width: viewW * scale, height: viewH * scale)
            context.stroke(Path(roundedRect: vpRect, cornerRadius: 3), with: .color(Color.blue.opacity(0.8)), lineWidth: 1.2)
            context.fill(Path(roundedRect: vpRect, cornerRadius: 3), with: .color(Color.blue.opacity(isDark ? 0.12 : 0.08)))
        }
        .frame(width: Self.mapWidth, height: Self.mapHeight)
        .background(isDark ? Color(red: 0.11, green: 0.12, blue: 0.15).opacity(0.90) : Color.white.opacity(0.92))
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.32), lineWidth: 1))
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let scaleX = (Self.mapWidth - 16) / max(1, bounds.width)
                    let scaleY = (Self.mapHeight - 16) / max(1, bounds.height)
                    let scale = min(scaleX, scaleY)
                    guard scale > 0 else { return }
                    let worldX = bounds.minX + (Double(value.location.x) - 8) / scale
                    let worldY = bounds.minY + (Double(value.location.y) - 8) / scale
                    store.centerOn(worldX: worldX, worldY: worldY, canvasSize: canvasSize)
                }
        )
    }

    nonisolated private static func worldBounds(for nodes: [DomainNodeSummary]) -> CGRect {
        guard !nodes.isEmpty else { return CGRect(x: 0, y: 0, width: 1000, height: 600) }
        let minX = (nodes.map(\.x).min() ?? 0) - 80
        let minY = (nodes.map(\.y).min() ?? 0) - 80
        let maxX = (nodes.map(\.x).max() ?? 0) + 260
        let maxY = (nodes.map(\.y).max() ?? 0) + 140
        return CGRect(x: minX, y: minY, width: max(200, maxX - minX), height: max(200, maxY - minY))
    }
}
