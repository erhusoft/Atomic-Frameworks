import Foundation
import CoreGraphics
import GraphViewStudioDomain

struct ForceGraphOptions: Equatable, Sendable {
    /// How far the Local mode can reach from the selected node, in links.
    static let localDepthRange = 1...5

    var showEdgeLabels: Bool = false
    var showArrows: Bool = false
    var showGrid: Bool = false
    var showMinimap: Bool = false
    /// Names the largest nodes, and more of them as the graph is zoomed in.
    var showLabels: Bool = true
    var showOrphans: Bool = true
    var forces = OverviewForceSettings()
    var localDepth: Int = 1
    var nodeScale: Double = 1.0
    /// How thick the links are, from 0 to 1.
    var lineThickness: Double = 0.3
    var hiddenTypes: Set<String> = []
    var hiddenLinkTypes: Set<String> = []
    var hiddenModules: Set<String> = []
}

struct Projected3DNode: Sendable {
    let node: DomainNodeSummary
    let screenX: Double
    let screenY: Double
    let depth: Double
    let scale: Double
}

enum ForceGraphEngine {
    /// Projects nodes onto a 3D sphere/cluster and rotates by `(yaw, pitch)`.
    static func project3D(
        nodes: [DomainNodeSummary],
        size: CGSize,
        yaw: Double,
        pitch: Double,
        zoom: Double
    ) -> [Projected3DNode] {
        guard !nodes.isEmpty else { return [] }
        let cx = Double(size.width) / 2
        let cy = Double(size.height) / 2
        let radius = min(Double(size.width), Double(size.height)) * 0.34 * zoom
        let cosY = cos(yaw), sinY = sin(yaw)
        let cosP = cos(pitch), sinP = sin(pitch)

        // Fibonacci sphere distribution grouped by module for stable 3D structure
        let sorted = nodes.sorted { ($0.moduleName, $0.title) < ($1.moduleName, $1.title) }
        let goldenAngle = Double.pi * (3.0 - sqrt(5.0))
        let count = max(1, sorted.count)

        var projected: [Projected3DNode] = []
        projected.reserveCapacity(sorted.count)

        for (i, node) in sorted.enumerated() {
            let y0 = count == 1 ? 0.0 : 1.0 - (Double(i) / Double(count - 1)) * 2.0
            let r = sqrt(max(0.0, 1.0 - y0 * y0))
            let theta = goldenAngle * Double(i)
            let x0 = cos(theta) * r
            let z0 = sin(theta) * r

            // Rotate around Y (yaw)
            let x1 = x0 * cosY + z0 * sinY
            let z1 = -x0 * sinY + z0 * cosY
            // Rotate around X (pitch)
            let y2 = y0 * cosP - z1 * sinP
            let z2 = y0 * sinP + z1 * cosP

            let perspective = 2.6 / (2.6 - z2 * 0.9)
            let sx = cx + x1 * radius * perspective
            let sy = cy + y2 * radius * perspective
            let scale = max(0.55, min(1.35, perspective * 0.88))

            projected.append(Projected3DNode(node: node, screenX: sx, screenY: sy, depth: z2, scale: scale))
        }

        // Back-to-front painter's order
        return projected.sorted { $0.depth < $1.depth }
    }
}
