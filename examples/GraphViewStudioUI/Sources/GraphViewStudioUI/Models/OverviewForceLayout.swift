import Foundation
import CoreGraphics
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct ForceGraphTopology: Sendable {
    struct Link: Sendable { let source: Int; let target: Int }
    let ids: [String]
    let groupIndex: [Int]
    let degree: [Int]
    let links: [Link]

    init(nodes: [DomainNodeSummary], edges: [DomainEdgeSummary]) {
        let ids = nodes.map(\.id)
        self.ids = ids
        let byID = Dictionary(uniqueKeysWithValues: ids.enumerated().map { ($1, $0) })
        let groups = Dictionary(grouping: nodes, by: \.moduleName).mapValues(\.count)
        let order = groups.keys.sorted { (-(groups[$0] ?? 0), $0) < (-(groups[$1] ?? 0), $1) }
        let groupIDs = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        groupIndex = nodes.map { groupIDs[$0.moduleName] ?? 0 }
        var counts = Array(repeating: 0, count: ids.count)
        var seen: Set<Int> = []
        var links: [Link] = []
        for edge in edges {
            guard let source = byID[edge.from], let target = byID[edge.to], source != target else { continue }
            let key = min(source, target) * ids.count + max(source, target)
            guard seen.insert(key).inserted else { continue }
            counts[source] += 1
            counts[target] += 1
            links.append(Link(source: source, target: target))
        }
        degree = counts
        self.links = links
    }

    /// The node at `index` and those linked to it.
    func neighbors(of index: Int) -> Set<Int> {
        var near: Set<Int> = [index]
        for link in links {
            if link.source == index { near.insert(link.target) }
            if link.target == index { near.insert(link.source) }
        }
        return near
    }
}

enum OverviewForceLayout {
    static func positions(nodes: [DomainNodeSummary], edges: [DomainEdgeSummary], separateGroups: Bool = false,
                          previous: [String: CGPoint] = [:], forces: OverviewForceSettings = .init(),
                          movesAll: Bool = false) -> [String: CGPoint] {
        let topology = ForceGraphTopology(nodes: nodes, edges: edges)
        let simulation = simulation(of: topology, nodes: nodes, separateGroups: separateGroups, previous: previous,
                                    movesAll: movesAll)
        var settings = forces
        settings.separateGroups = separateGroups
        for _ in 0..<steps where simulation.isActive { simulation.tick(topology: topology, settings: settings) }
        return Dictionary(uniqueKeysWithValues: zip(topology.ids, simulation.positions))
    }

    /// How many ticks a layout takes to settle.
    static let steps = 220

    /// A simulation about to lay out `nodes`. Run for ``steps`` it always ends in the same places, so a view can show it
    /// moving to where ``positions(nodes:edges:separateGroups:previous:forces:movesAll:)`` said.
    /// With `movesAll` it starts over from `previous`, those with a saved place included.
    static func simulation(of topology: ForceGraphTopology, nodes: [DomainNodeSummary], separateGroups: Bool,
                           previous: [String: CGPoint], movesAll: Bool = false) -> OverviewSimulation {
        let simulation = OverviewSimulation()
        let holdsSaved = !separateGroups && !movesAll
        let saved = Dictionary(uniqueKeysWithValues: nodes.filter(\.hasSavedPosition).map { ($0.id, CGPoint(x: $0.x, y: $0.y)) })
        simulation.reset(topology: topology, previous: previous.merging(holdsSaved ? saved : [:]) { _, saved in saved })
        if holdsSaved {
            for (index, id) in topology.ids.enumerated() {
                if let point = saved[id] { simulation.pin(index, at: point) }
            }
        }
        simulation.reheat(previous.isEmpty || movesAll ? 1 : 0.5)
        return simulation
    }
}

/// Physics and appearance knobs exposed by the graph settings panel. Every value is normalized to `0...1`.
struct OverviewForceSettings: Equatable, Sendable {
    var centerForce = 0.35
    var groupForce = 0.5
    var repelForce = 0.45
    var linkStrength = 0.5
    var linkDistance = 0.2
    /// Gives every group its own anchor around a circle, so clusters separate (groups mode).
    var separateGroups = false
}

enum ForceGraphGeometry {
    /// Andrew's monotone chain; returns the hull counter-clockwise without repeating the first point.
    static func convexHull(_ points: [CGPoint]) -> [CGPoint] {
        let sorted = points.sorted { $0.x != $1.x ? $0.x < $1.x : $0.y < $1.y }
        guard sorted.count > 2 else { return sorted }
        func cross(_ o: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
            (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
        }
        var lower: [CGPoint] = []
        for point in sorted {
            while lower.count >= 2 && cross(lower[lower.count - 2], lower[lower.count - 1], point) <= 0 { lower.removeLast() }
            lower.append(point)
        }
        var upper: [CGPoint] = []
        for point in sorted.reversed() {
            while upper.count >= 2 && cross(upper[upper.count - 2], upper[upper.count - 1], point) <= 0 { upper.removeLast() }
            upper.append(point)
        }
        return Array(lower.dropLast() + upper.dropLast())
    }

    /// Drops hull vertices closer than `spacing` to the last one kept, so a cluster laid out on a ring (thousands of
    /// nodes on its hull) gives a blob of a few hundred curves. Every dropped vertex lies within `spacing` of the
    /// shorter hull, which the blob's padding (twice that) still covers.
    static func thinned(_ hull: [CGPoint], spacing: CGFloat) -> [CGPoint] {
        guard hull.count > 8, spacing > 0 else { return hull }
        var kept = [hull[0]]
        for point in hull.dropFirst() where hypot(point.x - kept[kept.count - 1].x, point.y - kept[kept.count - 1].y) >= spacing {
            kept.append(point)
        }
        if kept.count > 3, hypot(kept[kept.count - 1].x - kept[0].x, kept[kept.count - 1].y - kept[0].y) < spacing { kept.removeLast() }
        return kept.count >= 3 ? kept : hull
    }

    /// The points a group's blob outlines: those within 1.8 times the median distance from their centroid (at least
    /// 40 pt), so stragglers pulled away by cross-group links do not stretch it.
    static func blobCore(_ points: [CGPoint]) -> [CGPoint] {
        guard !points.isEmpty else { return [] }
        var sumX: CGFloat = 0, sumY: CGFloat = 0
        for point in points {
            sumX += point.x
            sumY += point.y
        }
        let cx = sumX / CGFloat(points.count), cy = sumY / CGFloat(points.count)
        var distances = [CGFloat]()
        distances.reserveCapacity(points.count)
        for point in points { distances.append(hypot(point.x - cx, point.y - cy)) }
        var sorted = distances
        sorted.sort()
        let limit = max(40, sorted[sorted.count / 2] * 1.8)
        var core = [CGPoint]()
        core.reserveCapacity(points.count)
        for index in points.indices where distances[index] <= limit { core.append(points[index]) }
        return core
    }

    /// A smooth closed blob around the points: the hull pushed outward by `padding`, rounded with Catmull–Rom curves.
    static func blobPath(around points: [CGPoint], padding: CGFloat) -> Path {
        var path = Path()
        guard !points.isEmpty else { return path }
        let hull = thinned(convexHull(points), spacing: padding / 2)
        let center = CGPoint(x: hull.map(\.x).reduce(0, +) / CGFloat(hull.count), y: hull.map(\.y).reduce(0, +) / CGFloat(hull.count))
        if hull.count < 3 {
            let xs = points.map(\.x), ys = points.map(\.y)
            let rect = CGRect(x: xs.min()! - padding, y: ys.min()! - padding,
                              width: xs.max()! - xs.min()! + padding * 2, height: ys.max()! - ys.min()! + padding * 2)
            return Path(roundedRect: rect, cornerRadius: min(rect.width, rect.height) / 2)
        }
        // Push each hull vertex outward and add mid-edge vertices so the curve hugs the cluster.
        var ring: [CGPoint] = []
        for (index, point) in hull.enumerated() {
            let next = hull[(index + 1) % hull.count]
            for vertex in [point, CGPoint(x: (point.x + next.x) / 2, y: (point.y + next.y) / 2)] {
                let dx = vertex.x - center.x, dy = vertex.y - center.y
                let length = max(1, hypot(dx, dy))
                ring.append(CGPoint(x: vertex.x + dx / length * padding, y: vertex.y + dy / length * padding))
            }
        }
        let count = ring.count
        path.move(to: ring[0])
        for index in 0..<count {
            let p0 = ring[(index - 1 + count) % count], p1 = ring[index]
            let p2 = ring[(index + 1) % count], p3 = ring[(index + 2) % count]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            path.addCurve(to: p2, control1: c1, control2: c2)
        }
        path.closeSubpath()
        return path
    }
}

enum ForceGraph3D {
    /// A depth per node: groups start on different depth planes and links pull connected nodes together.
    static func depths(topology: ForceGraphTopology, extent: Double, spread: Double) -> [Double] {
        let count = topology.ids.count
        guard count > 0 else { return [] }
        let amplitude = max(1, extent) * (0.15 + spread * 0.85)
        var depths = (0..<count).map { index -> Double in
            let group = Double(topology.groupIndex[index])
            var hash = UInt64(truncatingIfNeeded: index &* 2_654_435_761) ^ 0x9E37_79B9
            hash = hash &* 0xBF58_476D_1CE4_E5B9
            let jitter = Double(hash % 1000) / 1000 - 0.5
            return (sin(group * 2.399 + 0.7) * 0.8 + jitter * 0.5) * amplitude
        }
        var neighbors = [[Int]](repeating: [], count: count)
        for link in topology.links {
            neighbors[link.source].append(link.target)
            neighbors[link.target].append(link.source)
        }
        for _ in 0..<6 {
            var next = depths
            for index in 0..<count where !neighbors[index].isEmpty {
                let average = neighbors[index].reduce(0) { $0 + depths[$1] } / Double(neighbors[index].count)
                next[index] = depths[index] * 0.6 + average * 0.4
            }
            depths = next
        }
        return depths
    }
}

/// An orbit camera around the graph's center.
struct ForceGraphCamera: Equatable, Sendable {
    var yaw = 0.6
    var pitch = 0.35

    struct Projection {
        let x: Double
        let y: Double
        let scale: Double
        let depth: Double
    }

    /// Projects a point given relative to the graph center; the result is relative to the screen center, before zoom.
    func project(x: Double, y: Double, z: Double, extent: Double) -> Projection {
        let cy = cos(yaw), sy = sin(yaw)
        let rx = x * cy - z * sy
        let rz = x * sy + z * cy
        let cp = cos(pitch), sp = sin(pitch)
        let ry = y * cp - rz * sp
        let depth = y * sp + rz * cp
        let distance = max(1, extent) * 2.4
        let scale = distance / max(distance * 0.2, distance + depth)
        return Projection(x: rx * scale, y: ry * scale, scale: scale, depth: depth)
    }
}

/// A d3-style velocity Verlet simulation: Barnes–Hut repulsion, springs on links and a centering pull.
/// The quadtree is built and walked with explicit stacks, so no step depends on the call stack.
final class OverviewSimulation {
    private(set) var xs: [Double] = []
    private(set) var ys: [Double] = []
    private var vxs: [Double] = []
    private var vys: [Double] = []
    private var pinned: [Int: CGPoint] = [:]
    private(set) var alpha = 1.0
    var alphaTarget = 0.0
    let alphaMin = 0.001
    let alphaDecay = 1 - pow(0.001, 1.0 / 300)

    var isActive: Bool { alpha >= alphaMin || alphaTarget > 0 }
    var positions: [CGPoint] { zip(xs, ys).map { CGPoint(x: $0, y: $1) } }

    func reset(topology: ForceGraphTopology, previous: [String: CGPoint]) {
        let count = topology.ids.count
        xs = .init(repeating: 0, count: count)
        ys = .init(repeating: 0, count: count)
        vxs = .init(repeating: 0, count: count)
        vys = .init(repeating: 0, count: count)
        pinned.removeAll()
        var placed = [Bool](repeating: false, count: count)
        for (index, id) in topology.ids.enumerated() {
            if let point = previous[id] {
                xs[index] = point.x
                ys[index] = point.y
                placed[index] = true
            }
        }
        let reused = placed.filter { $0 }.count
        // Place new nodes next to an already placed neighbor when there is one, else on a phyllotaxis spiral.
        var neighbors = [[Int]](repeating: [], count: count)
        for link in topology.links {
            neighbors[link.source].append(link.target)
            neighbors[link.target].append(link.source)
        }
        let golden = Double.pi * (3 - 5.0.squareRoot())
        var spiral = reused
        for index in 0..<count where !placed[index] {
            if reused > 0, let anchor = neighbors[index].first(where: { placed[$0] }) {
                let angle = Double(index) * golden
                xs[index] = xs[anchor] + cos(angle) * 18
                ys[index] = ys[anchor] + sin(angle) * 18
            } else {
                let radius = 14 * (0.5 + Double(spiral)).squareRoot()
                let angle = Double(spiral) * golden
                xs[index] = radius * cos(angle)
                ys[index] = radius * sin(angle)
                spiral += 1
            }
            placed[index] = true
        }
        alpha = reused == 0 ? 1 : (reused == count ? 0.12 : 0.5)
    }

    func reheat(_ value: Double = 0.5) { alpha = max(alpha, value) }

    /// Moves a node without pinning it (used to seed a layout).
    func pin(_ index: Int, at point: CGPoint) {
        guard xs.indices.contains(index) else { return }
        pinned[index] = point
        xs[index] = point.x
        ys[index] = point.y
        vxs[index] = 0
        vys[index] = 0
    }

    func unpin(_ index: Int) { pinned[index] = nil }

    func tick(topology: ForceGraphTopology, settings: OverviewForceSettings) {
        let count = xs.count
        guard count > 0, topology.ids.count == count else { return }
        alpha += (alphaTarget - alpha) * alphaDecay
        applyLinks(topology, settings)
        applyRepulsion(settings)
        applyGroupCohesion(topology, settings)
        let center = (0.01 + settings.centerForce * 0.09) * (settings.separateGroups ? 0.2 : 1)
        let decay = 0.6
        for index in 0..<count {
            vxs[index] -= xs[index] * center * alpha
            vys[index] -= ys[index] * center * alpha
            if let point = pinned[index] {
                xs[index] = point.x
                ys[index] = point.y
                vxs[index] = 0
                vys[index] = 0
                continue
            }
            vxs[index] *= decay
            vys[index] *= decay
            xs[index] += vxs[index]
            ys[index] += vys[index]
        }
    }

    private func applyLinks(_ topology: ForceGraphTopology, _ settings: OverviewForceSettings) {
        let distance = 24 + settings.linkDistance * 220
        let strengthScale = 0.15 + settings.linkStrength * 1.7
        for link in topology.links {
            let s = link.source, t = link.target
            let sourceDegree = Double(max(1, topology.degree[s])), targetDegree = Double(max(1, topology.degree[t]))
            var dx = xs[t] + vxs[t] - xs[s] - vxs[s]
            var dy = ys[t] + vys[t] - ys[s] - vys[s]
            if dx == 0 && dy == 0 { dx = 1e-3 * Double(s % 7 + 1); dy = 1e-3 * Double(t % 5 + 1) }
            let length = (dx * dx + dy * dy).squareRoot()
            var strength = min(1, strengthScale / min(sourceDegree, targetDegree))
            // When groups are separated, links across groups barely pull so each cluster can stand on its own.
            if settings.separateGroups && topology.groupIndex[s] != topology.groupIndex[t] { strength *= 0.02 }
            let factor = (length - distance) / length * alpha * strength
            dx *= factor
            dy *= factor
            let bias = sourceDegree / (sourceDegree + targetDegree)
            vxs[t] -= dx * bias
            vys[t] -= dy * bias
            vxs[s] += dx * (1 - bias)
            vys[s] += dy * (1 - bias)
        }
    }

    /// Pulls every node toward the centroid of its group, so modules gather into colored clusters.
    private func applyGroupCohesion(_ topology: ForceGraphTopology, _ settings: OverviewForceSettings) {
        let groups = (topology.groupIndex.max() ?? -1) + 1
        guard groups > 1 else { return }
        let strength = settings.groupForce * (settings.separateGroups ? 0.2 : 0.06)
        guard strength > 0 || settings.separateGroups else { return }
        var sumX = [Double](repeating: 0, count: groups)
        var sumY = [Double](repeating: 0, count: groups)
        var counts = [Double](repeating: 0, count: groups)
        for index in xs.indices {
            let group = topology.groupIndex[index]
            sumX[group] += xs[index]
            sumY[group] += ys[index]
            counts[group] += 1
        }
        for index in xs.indices {
            let group = topology.groupIndex[index]
            guard counts[group] > 1 else { continue }
            vxs[index] += (sumX[group] / counts[group] - xs[index]) * strength * alpha
            vys[index] += (sumY[group] / counts[group] - ys[index]) * strength * alpha
        }
        guard settings.separateGroups else { return }
        // Each group keeps its own shape and is moved as a whole towards a slot on a ring; slots are sized by the
        // group's expected footprint so big clusters get more room.
        let spread = 0.6 + settings.linkDistance
        let footprint = counts.map { $0 > 0 ? 22 * $0.squareRoot() * spread + 40 : 0 }
        let circumference = footprint.reduce(0, +) * 2 * 1.3
        let ring = max(footprint.max() ?? 0, circumference / (2 * .pi))
        let shift = (0.06 + settings.groupForce * 0.16) * alpha
        var angle = 0.0
        var offsetX = [Double](repeating: 0, count: groups)
        var offsetY = [Double](repeating: 0, count: groups)
        for group in 0..<groups where counts[group] > 0 {
            let share = footprint[group] * 2 * 1.3 / circumference * 2 * .pi
            let slot = angle + share / 2
            angle += share
            let radius = groups == 1 ? 0 : ring
            offsetX[group] = (cos(slot) * radius - sumX[group] / counts[group]) * shift
            offsetY[group] = (sin(slot) * radius - sumY[group] / counts[group]) * shift
        }
        for index in xs.indices {
            vxs[index] += offsetX[topology.groupIndex[index]]
            vys[index] += offsetY[topology.groupIndex[index]]
        }
    }

    // MARK: Barnes–Hut

    private var cellX: [Double] = []
    private var cellY: [Double] = []
    private var cellHalf: [Double] = []
    private var cellMass: [Double] = []
    private var cellComX: [Double] = []
    private var cellComY: [Double] = []
    private var cellBody: [Int] = []
    private var cellChild: [Int] = []
    private var cellParent: [Int] = []
    private var leafOf: [Int] = []

    private func makeCell(x: Double, y: Double, half: Double, parent: Int) -> Int {
        cellX.append(x); cellY.append(y); cellHalf.append(half)
        cellMass.append(0); cellComX.append(0); cellComY.append(0)
        cellBody.append(-1); cellParent.append(parent)
        cellChild.append(contentsOf: [-1, -1, -1, -1])
        return cellX.count - 1
    }

    private func quadrant(_ cell: Int, _ x: Double, _ y: Double) -> Int {
        (x >= cellX[cell] ? 1 : 0) + (y >= cellY[cell] ? 2 : 0)
    }

    private func child(_ cell: Int, _ quadrant: Int) -> Int {
        if cellChild[cell * 4 + quadrant] >= 0 { return cellChild[cell * 4 + quadrant] }
        let half = cellHalf[cell] / 2
        let created = makeCell(x: cellX[cell] + (quadrant & 1 == 1 ? half : -half),
                               y: cellY[cell] + (quadrant & 2 == 2 ? half : -half), half: half, parent: cell)
        cellChild[cell * 4 + quadrant] = created
        return created
    }

    private func buildTree() {
        let count = xs.count
        cellX.removeAll(keepingCapacity: true); cellY.removeAll(keepingCapacity: true)
        cellHalf.removeAll(keepingCapacity: true); cellMass.removeAll(keepingCapacity: true)
        cellComX.removeAll(keepingCapacity: true); cellComY.removeAll(keepingCapacity: true)
        cellBody.removeAll(keepingCapacity: true); cellChild.removeAll(keepingCapacity: true)
        cellParent.removeAll(keepingCapacity: true)
        var minX = Double.infinity, minY = Double.infinity, maxX = -Double.infinity, maxY = -Double.infinity
        for index in 0..<count {
            minX = min(minX, xs[index]); maxX = max(maxX, xs[index])
            minY = min(minY, ys[index]); maxY = max(maxY, ys[index])
        }
        let half = max(maxX - minX, maxY - minY) / 2 + 1
        _ = makeCell(x: (minX + maxX) / 2, y: (minY + maxY) / 2, half: half, parent: -1)
        let maxDepth = 48
        leafOf.removeAll(keepingCapacity: true)
        leafOf.append(contentsOf: repeatElement(0, count: count))
        for body in 0..<count {
            var cell = 0
            var depth = 0
            while true {
                let hasChildren = cellChild[cell * 4] >= 0 || cellChild[cell * 4 + 1] >= 0
                    || cellChild[cell * 4 + 2] >= 0 || cellChild[cell * 4 + 3] >= 0
                if hasChildren {
                    cell = child(cell, quadrant(cell, xs[body], ys[body]))
                    depth += 1
                    continue
                }
                if cellBody[cell] == -1 {
                    cellBody[cell] = body
                    leafOf[body] = cell
                    break
                }
                if depth >= maxDepth || cellBody[cell] == -2
                    || (xs[cellBody[cell]] == xs[body] && ys[cellBody[cell]] == ys[body]) {
                    // Coincident bodies share one aggregate leaf.
                    cellBody[cell] = -2
                    leafOf[body] = cell
                    break
                }
                let existing = cellBody[cell]
                cellBody[cell] = -1
                let moved = child(cell, quadrant(cell, xs[existing], ys[existing]))
                cellBody[moved] = existing
                leafOf[existing] = moved
            }
        }
        for body in 0..<count {
            let cell = leafOf[body]
            cellMass[cell] += 1
            cellComX[cell] += xs[body]
            cellComY[cell] += ys[body]
        }
        // Children are always created after their parents, so a reverse sweep accumulates bottom-up.
        for index in stride(from: cellX.count - 1, through: 1, by: -1) {
            let parent = cellParent[index]
            cellMass[parent] += cellMass[index]
            cellComX[parent] += cellComX[index]
            cellComY[parent] += cellComY[index]
        }
        for index in cellX.indices where cellMass[index] > 0 {
            cellComX[index] /= cellMass[index]
            cellComY[index] /= cellMass[index]
        }
    }

    /// Splits the repulsion between cores for large graphs; off only to compare with the one-thread result.
    private var forceX: [Double] = []
    private var forceY: [Double] = []

    /// Every body's push from all others, through the quadtree. Each body's force is summed on its own and in the same
    /// order whatever the thread, so the result does not depend on how the bodies are split between cores.
    private func applyRepulsion(_ settings: OverviewForceSettings) {
        let count = xs.count
        guard count > 1 else { return }
        buildTree()
        if forceX.count != count {
            forceX = [Double](repeating: 0, count: count)
            forceY = [Double](repeating: 0, count: count)
        }
        let strength = -(18 + settings.repelForce * 420) * alpha
        xs.withUnsafeBufferPointer { xs in ys.withUnsafeBufferPointer { ys in
        cellComX.withUnsafeBufferPointer { comX in cellComY.withUnsafeBufferPointer { comY in
        cellMass.withUnsafeBufferPointer { mass in cellHalf.withUnsafeBufferPointer { half in
        cellBody.withUnsafeBufferPointer { body in cellChild.withUnsafeBufferPointer { child in
        forceX.withUnsafeMutableBufferPointer { fx in forceY.withUnsafeMutableBufferPointer { fy in
            let job = RepulsionJob(xs: xs.baseAddress!, ys: ys.baseAddress!, comX: comX.baseAddress!, comY: comY.baseAddress!,
                                   mass: mass.baseAddress!, half: half.baseAddress!, body: body.baseAddress!,
                                   child: child.baseAddress!, fx: fx.baseAddress!, fy: fy.baseAddress!,
                                   count: count, strength: strength)
            // Small graphs are not worth the threads.
            let chunks = count < 1_500 ? 1 : min(count / 256, ProcessInfo.processInfo.activeProcessorCount * 4)
            if chunks == 1 {
                job.run(chunk: 0, of: 1)
            } else {
                DispatchQueue.concurrentPerform(iterations: chunks) { @Sendable chunk in job.run(chunk: chunk, of: chunks) }
            }
        } }
        } }
        } }
        } }
        } }
        for index in 0..<count {
            vxs[index] += forceX[index]
            vys[index] += forceY[index]
        }
    }
}

/// The Barnes–Hut walk for a slice of the bodies, on raw buffers so worker threads can share the tree. Reads the
/// tree and positions; writes only its own bodies' forces.
private struct RepulsionJob: @unchecked Sendable {
    let xs, ys, comX, comY, mass, half: UnsafePointer<Double>
    let body, child: UnsafePointer<Int>
    let fx, fy: UnsafeMutablePointer<Double>
    let count: Int
    /// Already scaled by alpha.
    let strength: Double

    func run(chunk: Int, of chunks: Int) {
        let theta2 = 0.81
        let distanceMin2 = 1.0
        var stack: [Int] = []
        stack.reserveCapacity(512)
        for current in (count * chunk / chunks)..<(count * (chunk + 1) / chunks) {
            let x = xs[current], y = ys[current]
            var sumX = 0.0, sumY = 0.0
            stack.removeAll(keepingCapacity: true)
            stack.append(0)
            while let cell = stack.popLast() {
                let cellMass = mass[cell]
                if cellMass == 0 { continue }
                let cellBody = body[cell]
                if cellBody == current { continue }
                var dx = comX[cell] - x
                var dy = comY[cell] - y
                let width = half[cell] * 2
                var distance2 = dx * dx + dy * dy
                if cellBody >= 0 || cellBody == -2 || width * width / theta2 < distance2 {
                    if dx == 0 && dy == 0 {
                        dx = 1e-3 * Double(current % 11 + 1) - 6e-3
                        dy = 1e-3 * Double(current % 13 + 1) - 7e-3
                        distance2 = dx * dx + dy * dy
                    }
                    if distance2 < distanceMin2 { distance2 = (distanceMin2 * distance2).squareRoot() }
                    let w = strength * cellMass / distance2
                    sumX += dx * w
                    sumY += dy * w
                    continue
                }
                for quadrant in 0..<4 {
                    let next = child[cell * 4 + quadrant]
                    if next >= 0 { stack.append(next) }
                }
            }
            fx[current] = sumX
            fy[current] = sumY
        }
    }
}

