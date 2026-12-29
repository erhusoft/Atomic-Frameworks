import Foundation
import GraphViewStudioDomain
import Synchronization
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// What a press on the graph does.
private enum CanvasTool { case select, pan, connect }

/// The graph of the map in the modes that draw it as dots and lines. This view follows the map; ``GraphSurface``, inside,
/// follows the pointer and the nodes as they move.
@MainActor
struct GraphCanvasView: View {
    @Bindable var store: StudioWorkspaceStore
    @State private var canvasTool: CanvasTool = .select
    @State private var connectionStart: String?
    /// What the canvas fits, which does not follow the nodes as they are moved.
    @State private var fitted: (key: FitKey, bounds: CGRect)?

    /// What makes the canvas fit the graph again.
    private struct FitKey: Equatable {
        let mode: StudioMode
        let ids: [String]
        let selection: String?
        let layout: Int
        let request: Int
    }

    var body: some View {
        let scene = GraphScene(nodes: store.visibleNodes, edges: store.visibleEdges, mode: store.mode,
                               selection: store.selectedNodeID, groups: store.groupPositions, linkTypes: store.linkTypeCounts,
                               color: store.moduleColor)
        // The history keeps the scale of the whole map as nodes come and go.
        let fitNodes = store.mode == .history ? store.filteredNodes : scene.nodes
        let key = FitKey(mode: store.mode, ids: fitNodes.map(\.id), selection: store.mode == .local ? store.selectedNodeID : nil,
                         layout: store.layoutRun?.revision ?? 0, request: store.fitRevision)
        let whole = store.mode == .history ? GraphScene.bounds(of: fitNodes.map { CGPoint(x: $0.x, y: $0.y) }, mode: .history)
            : scene.bounds
        let bounds = fitted.flatMap { $0.key == key ? $0.bounds : nil } ?? whole
        return GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                store.studioCanvasColor
                if !scene.nodes.isEmpty {
                    GraphSurface(store: store, scene: scene, bounds: bounds, size: size, tool: canvasTool,
                                 connectionStart: $connectionStart)
                } else {
                    ContentUnavailableView(store.mode == .local ? "Select a node" : "No nodes to display",
                                           systemImage: "circle.hexagongrid")
                }
                if !store.isExportingCanvas {
                    GraphModePanels(store: store, viewportWidth: size.width)
                    VStack(spacing: 7) {
                        Spacer(minLength: 0)
                        if store.mode == .history, let history = store.history, !history.keys.isEmpty {
                            HistoryTimelineView(store: store, history: history)
                        }
                        HStack {
                            Text("\(scene.nodes.count) nodes · \(scene.links.count) links")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                        }
                        .allowsHitTesting(false)
                        GraphControls(store: store, bounds: bounds, size: size, tool: $canvasTool, connectionStart: $connectionStart)
                    }
                    .padding(12)
                }
            }
            .clipped()
        }
        .onAppear { configureMode() }
        .onChange(of: store.mode) { _, _ in configureMode() }
        .onChange(of: key, initial: true) { _, key in fitted = (key, whole) }
    }

    private func configureMode() {
        connectionStart = nil
        if store.mode == .groups { store.prepareGroups() }
    }
}

/// The tools and the zoom, under the graph.
@MainActor
private struct GraphControls: View {
    @Bindable var store: StudioWorkspaceStore
    let bounds: CGRect
    let size: CGSize
    @Binding var tool: CanvasTool
    @Binding var connectionStart: String?

    var body: some View {
        let view = GraphViewport(bounds: bounds, mode: store.mode, size: size, zoom: store.zoom,
                                 offset: CGPoint(x: store.panX, y: store.panY))
        return HStack(spacing: 9) {
            Button { tool = .select } label: { Image(systemName: "cursorarrow") }
                .accessibilityLabel("Select nodes")
                .foregroundStyle(tool == .select ? Color.blue : Color.gray)
            Button { tool = .pan } label: { Image(systemName: "hand.draw") }
                .accessibilityLabel("Pan graph")
                .foregroundStyle(tool == .pan ? Color.blue : Color.gray)
            Button { tool = .connect; connectionStart = nil } label: { Image(systemName: "link") }
                .accessibilityLabel("Connect nodes")
                .foregroundStyle(tool == .connect ? Color.blue : Color.gray)
            Button { store.activeSheet = .addNode } label: { Image(systemName: "plus") }
                .accessibilityLabel("Add node")
            Divider().frame(height: 14)
            Button("−") { zoom(by: 1 / 1.2, view) }.accessibilityLabel("Zoom out")
            Text("\(Int((view.scale * 100).rounded()))%").monospacedDigit().frame(minWidth: 39)
            Button("+") { zoom(by: 1.2, view) }.accessibilityLabel("Zoom in")
            Divider().frame(height: 14)
            Button("Fit") { store.fitCanvas() }
            Button("Reset") { store.resetViewport() }
        }
        .buttonStyle(.plain)
        .font(.system(size: 11, weight: .medium))
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(store.studioPanelColor)
        .cornerRadius(8)
    }

    private func zoom(by factor: Double, _ view: GraphViewport) {
        store.zoomCanvas(by: factor, around: view.center, center: view.center, range: view.zoomRange)
    }
}

/// The graph itself: it draws the nodes where they are at each moment, and takes the pointer, the wheel and the pinches.
@MainActor
private struct GraphSurface: View {
    @Bindable var store: StudioWorkspaceStore
    let scene: GraphScene
    let bounds: CGRect
    let size: CGSize
    let tool: CanvasTool
    @Binding var connectionStart: String?

    @State private var motion = GraphMotion()
    @State private var gestureStart: GestureStart?
    @State private var hovered: String?
    @State private var rotationStart = Date()
    @State private var lastClick: (id: String, time: Date)?

    private struct GestureStart {
        let node: Int?
        let position: CGPoint?
        let pan: CGPoint
        let yaw: Double
        let pitch: Double
        var hasMoved = false
    }

    /// What says where the nodes go, and how they are seen.
    private struct Layout: Equatable {
        let mode: StudioMode
        let ids: [String]
        let positions: [CGPoint]
        let run: Int
        let view: GraphViewport

        func placesNodes(as other: Layout) -> Bool {
            mode == other.mode && run == other.run && ids == other.ids && positions == other.positions
        }
    }

    private var view: GraphViewport {
        GraphViewport(bounds: bounds, mode: scene.mode, size: size, zoom: store.zoom, offset: CGPoint(x: store.panX, y: store.panY))
    }

    var body: some View {
        let view = view
        ZStack {
            graph(view)
            if !store.isExportingCanvas, store.options.showMinimap && store.mode != .threeD {
                minimap(view)
                    .frame(width: 140, height: 96)
                    .padding(12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
        }
        .onChange(of: Layout(mode: scene.mode, ids: scene.ids, positions: scene.positions, run: store.layoutRun?.revision ?? 0,
                             view: view), initial: true) { old, new in
            if motion.ids.isEmpty || !new.placesNodes(as: old) { follow(new.view, from: old.view, changedMode: old.mode != new.mode) }
        }
        .onChange(of: store.options.forces) { heat(0.35) }
        .onChange(of: store.autoRotate3D) { wasRotating, rotating in
            if wasRotating && !rotating { store.cameraYaw += elapsedRotation(at: Date()) }
            rotationStart = Date()
        }
        .onChange(of: store.mode) { _, _ in
            rotationStart = Date()
            gestureStart = nil
            hovered = nil
        }
        .task(id: motion.isRunning) { await motion.play() }
    }

    private func elapsedRotation(at date: Date) -> Double {
        date.timeIntervalSince(rotationStart) * (0.08 + store.cameraSpeed * 0.45)
    }

    // MARK: Movement

    private var forces: OverviewForceSettings {
        var forces = store.options.forces
        forces.separateGroups = scene.mode == .groups
        return forces
    }

    /// The nodes the forces do not move: those with a place in the map, and the one the Local graph is built around.
    private var pinned: Set<Int> {
        if scene.mode == .local { return scene.selection.map { [$0] } ?? [] }
        guard scene.mode != .groups else { return [] }
        return Set(scene.nodes.indices.filter { scene.nodes[$0].hasSavedPosition })
    }

    /// Takes the nodes to where the scene has them, from where they were seen before.
    private func follow(_ view: GraphViewport, from old: GraphViewport, changedMode: Bool) {
        let store = store, groups = scene.mode == .groups, isLocal = scene.mode == .local
        motion.settled = { places in
            if !isLocal { store.adoptLayout(places, groups: groups) }
        }
        // An image shows the graph at rest.
        if store.isExportingCanvas { return motion.show(scene.ids, at: scene.positions, duration: 0) }
        let run = store.takeLayoutRun()
        if let run, run.start == nil {
            if motion.ids != scene.ids { motion.show(scene.ids, at: scene.positions, duration: 0) }
            heat(0.5)
        } else if let run, let start = run.start, scene.mode == .global || groups,
                  scene.ids.count == store.nodes.count, store.visibleEdges.count == store.edges.count {
            // The map was just laid out: show how, from where the nodes were to where they already are in the store.
            motion.run(OverviewForceLayout.simulation(of: scene.topology, nodes: scene.nodes, separateGroups: groups, previous: start,
                                                      movesAll: run.movesAll),
                       topology: scene.topology, settings: forces, steps: OverviewForceLayout.steps)
        } else if changedMode || !motion.isSimulating || motion.ids != scene.ids {
            motion.convert { view.world(old.point($0)) }
            // In Local the others come out of the node they are around.
            let origin = isLocal ? scene.selection.flatMap { motion.ids.firstIndex(of: scene.ids[$0]) }.map { motion.positions[$0] } : nil
            motion.show(scene.ids, at: scene.positions, from: origin)
        }
    }

    private func heat(_ heat: Double) {
        guard scene.mode != .threeD else { return }
        motion.heat(heat, topology: scene.topology, settings: forces, pinned: pinned)
    }

    // MARK: Drawing

    private func renderer(_ view: GraphViewport, camera: ForceGraphCamera) -> GraphRenderer {
        GraphRenderer(scene: scene, positions: motion.ids == scene.ids ? motion.positions : scene.positions, view: view,
                      options: store.options, isDark: store.isDarkMode, showNeighborLinks: store.traceNeighborLinks,
                      camera: camera, spread: store.spread3D, depthScale: store.depthScale3D, depthField: store.showDepthField,
                      newest: scene.mode == .history ? store.recentHistoryIDs : [], hovered: hovered.flatMap { scene.index[$0] },
                      connectionStart: connectionStart, path: store.currentPath?.nodes ?? [], labelsAll: store.isExportingCanvas)
    }

    private func graph(_ view: GraphViewport) -> some View {
        let orbit = store.mode == .threeD && store.autoRotate3D && gestureStart == nil
        return TimelineView(.animation(minimumInterval: 1.0 / 28, paused: !orbit)) { time in
            let camera = ForceGraphCamera(yaw: store.cameraYaw + (orbit ? elapsedRotation(at: time.date) : 0),
                                          pitch: store.cameraPitch)
            let renderer = renderer(view, camera: camera)
            Canvas { context, _ in
                canvasDraws.add(1, ordering: .relaxed)
                renderer.draw(in: &context)
            }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if gestureStart == nil {
                            if orbit {
                                store.cameraYaw = camera.yaw
                                rotationStart = Date()
                            }
                            let hit = tool == .select ? renderer.hit(value.startLocation) : nil
                            gestureStart = GestureStart(node: hit, position: hit.map { renderer.positions[$0] },
                                                        pan: view.offset, yaw: camera.yaw, pitch: camera.pitch)
                        }
                        dragged(value.translation, view)
                    }
                    .onEnded { value in
                        let start = gestureStart
                        gestureStart = nil
                        rotationStart = Date()
                        if start?.hasMoved != true { click(renderer.hit(value.location).map { scene.ids[$0] }) }
                        else if let node = start?.node { drop(node) }
                    })
                .canvasInput(wheel: { wheel($0, at: $1, view) }, pinch: { zoom(by: $0, around: $1, view) }, hover: { point in
                    // While something is dragged or turns, what is under the pointer changes by itself.
                    let node = gestureStart == nil && !orbit ? point.flatMap(renderer.hit).map { scene.ids[$0] } : nil
                    if node != hovered { hovered = node }
                })
        }
    }

    // MARK: Pointer

    private func dragged(_ translation: CGSize, _ view: GraphViewport) {
        guard var start = gestureStart else { return }
        let dx = translation.width, dy = translation.height
        guard start.hasMoved || hypot(dx, dy) > 3 else { return }
        if !start.hasMoved {
            start.hasMoved = true
            gestureStart = start
        }
        if store.mode == .threeD && tool != .pan && !HeldKeys.shift {
            store.cameraYaw = start.yaw + dx * 0.008
            store.cameraPitch = min(1.35, max(-1.35, start.pitch + dy * 0.008))
        } else if store.mode != .threeD, let node = start.node, let point = start.position {
            motion.drag(node, to: CGPoint(x: point.x + dx / view.scale, y: point.y + dy / view.scale),
                        topology: scene.topology, settings: forces, pinned: pinned)
        } else {
            store.panX = start.pan.x + dx
            store.panY = start.pan.y + dy
        }
    }

    private func drop(_ node: Int) {
        guard store.mode != .threeD, motion.ids == scene.ids, motion.positions.indices.contains(node) else { return }
        let point = motion.positions[node], id = scene.ids[node]
        // The Local graph settles around its node again; elsewhere what is moved stays where it was put.
        motion.drop(node, stays: store.mode != .local || node == scene.selection)
        if store.mode == .groups { store.moveGroupNode(id: id, to: point) }
        else if store.mode != .local { store.moveNode(id: id, to: point.x, y: point.y) }
    }

    /// A click selects; a second one opens the Local graph of the node, and with ⌘ it opens its file in Xcode.
    private func click(_ id: String?) {
        guard tool != .pan else { return }
        if let id, HeldKeys.command {
            store.selectedNodeID = id
            store.openSelectedNodeInXcode()
            return
        }
        if tool == .connect {
            if let first = connectionStart, let id, first != id {
                store.connect(from: first, to: id)
                connectionStart = nil
            } else {
                connectionStart = id
            }
            store.selectedNodeID = id
            return
        }
        // The Local graph is built around the selection: a click on nothing would empty it.
        if id == nil && store.mode == .local { return }
        let now = Date()
        let isDouble = lastClick.map { $0.id == id && now.timeIntervalSince($0.time) < 0.4 } ?? false
        lastClick = isDouble ? nil : id.map { ($0, now) }
        store.selectedNodeID = id
        if isDouble { store.mode = .local }
    }

    /// The wheel of a mouse zooms. A trackpad moves the graph, and zooms with ⌘; in 3D it always zooms.
    private func wheel(_ stroke: WheelStroke, at point: CGPoint, _ view: GraphViewport) -> Bool {
        if stroke.isPrecise && !stroke.command && store.mode != .threeD {
            store.panX += stroke.deltaX
            store.panY += stroke.deltaY
        } else {
            zoom(by: stroke.zoomFactor, around: point, view)
        }
        return true
    }

    private func zoom(by factor: Double, around point: CGPoint, _ view: GraphViewport) {
        store.zoomCanvas(by: factor, around: store.mode == .threeD ? view.center : point, center: view.center, range: view.zoomRange)
    }

    private func minimap(_ view: GraphViewport) -> some View {
        let mini = GraphViewport(bounds: bounds, mode: scene.mode, size: CGSize(width: 140, height: 96), zoom: 1, offset: .zero)
        let positions = motion.ids == scene.ids ? motion.positions : scene.positions
        let scene = scene
        return Canvas { context, _ in
            for (index, position) in positions.enumerated() {
                let center = mini.point(position)
                let dot = CGRect(x: center.x - 1.5, y: center.y - 1.5, width: 3, height: 3)
                context.fill(Path(ellipseIn: dot), with: .color(scene.colors[index]))
            }
            let origin = mini.point(view.world(.zero))
            let opposite = mini.point(view.world(CGPoint(x: view.size.width, y: view.size.height)))
            context.stroke(Path(CGRect(x: origin.x, y: origin.y, width: opposite.x - origin.x, height: opposite.y - origin.y)),
                           with: .color(.blue.opacity(0.7)), lineWidth: 1)
        }
        .background(store.studioPanelColor)
        .cornerRadius(8)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { gesture in
            let point = mini.world(gesture.location)
            store.panX = (view.origin.x - point.x) * view.scale
            store.panY = (view.origin.y - point.y) * view.scale
        })
    }
}

/// What the graph shows, as lists that a frame goes through by index.
private struct GraphScene: Sendable {
    struct Link: Sendable {
        let source: Int
        let target: Int
        let edge: DomainEdgeSummary
        /// The color and the dashes of its type, if it has any.
        let color: Color?
        let isDashed: Bool
    }

    let nodes: [DomainNodeSummary]
    let ids: [String]
    let index: [String: Int]
    let links: [Link]
    let topology: ForceGraphTopology
    let mode: StudioMode
    let selection: Int?
    let positions: [CGPoint]
    let colors: [Color]
    let near: Set<Int>
    /// The nodes from the one with most links to the one with fewest, for the names that matter most to go first.
    let byDegree: [Int]
    let depths: [Double]
    let bounds: CGRect

    @MainActor
    init(nodes: [DomainNodeSummary], edges: [DomainEdgeSummary], mode: StudioMode, selection: String?,
         groups: [String: CGPoint], linkTypes: [DomainLinkTypeCount], color: (String) -> Color) {
        self.nodes = nodes
        self.mode = mode
        let topology = ForceGraphTopology(nodes: nodes, edges: edges)
        self.topology = topology
        ids = topology.ids
        let index = Dictionary(uniqueKeysWithValues: topology.ids.enumerated().map { ($1, $0) })
        self.index = index
        let selected = selection.flatMap { index[$0] }
        self.selection = selected
        let types = Dictionary(uniqueKeysWithValues: linkTypes.map { ($0.id, $0) })
        var seen: Set<Int> = []
        links = edges.compactMap { edge in
            guard let source = index[edge.from], let target = index[edge.to], source != target,
                  seen.insert(min(source, target) * nodes.count + max(source, target)).inserted else { return nil }
            let type = types[edge.typeID]
            return Link(source: source, target: target, edge: edge, color: type?.color?.uiColor, isDashed: type?.isDashed ?? false)
        }
        let colorsByModule = Dictionary(uniqueKeysWithValues: Set(nodes.map(\.moduleName)).map { ($0, color($0)) })
        colors = nodes.map { $0.colorOverride?.uiColor ?? colorsByModule[$0.moduleName] ?? .gray }
        near = selected.map { topology.neighbors(of: $0) } ?? []
        byDegree = topology.degree.indices.sorted { topology.degree[$0] != topology.degree[$1]
            ? topology.degree[$0] > topology.degree[$1] : $0 < $1 }
        let local = mode == .local ? selected.map { Self.arrangeLocal($0, topology: topology) } : nil
        positions = nodes.enumerated().map { offset, node in
            local?[offset] ?? (mode == .groups ? groups[node.id] : nil) ?? CGPoint(x: node.x, y: node.y)
        }
        bounds = Self.bounds(of: positions, mode: mode)
        depths = mode == .threeD ? ForceGraph3D.depths(topology: topology, extent: max(bounds.width, bounds.height) * 0.5,
                                                     spread: 1) : []
    }

    /// The room `points` take, with a margin.
    static func bounds(of points: [CGPoint], mode: StudioMode) -> CGRect {
        let left = points.map(\.x).min() ?? 0, right = points.map(\.x).max() ?? 0
        let top = points.map(\.y).min() ?? 0, bottom = points.map(\.y).max() ?? 0
        let margin: CGFloat = mode == .groups ? 75 : mode == .local ? 30 : 35
        return CGRect(x: left - margin, y: top - margin, width: max(1, right - left + 2 * margin),
                      height: max(1, bottom - top + 2 * margin))
    }

    /// The nodes in rings around `root`, by how many links away they are.
    private static func arrangeLocal(_ root: Int, topology: ForceGraphTopology) -> [Int: CGPoint] {
        var neighbors = [[Int]](repeating: [], count: topology.ids.count)
        for link in topology.links {
            neighbors[link.source].append(link.target)
            neighbors[link.target].append(link.source)
        }
        var positions = [root: CGPoint.zero]
        var frontier = [root]
        var depth = 1
        while !frontier.isEmpty {
            let next = Set(frontier.flatMap { neighbors[$0] }).filter { positions[$0] == nil }
                .sorted { topology.ids[$0] < topology.ids[$1] }
            for (offset, node) in next.enumerated() {
                let angle = Double(offset) * 2 * .pi / Double(next.count) + 0.50 * Double(depth)
                let radius = 105 * Double(depth)
                positions[node] = CGPoint(x: cos(angle) * radius, y: sin(angle) * radius * 0.72)
            }
            frontier = next
            depth += 1
        }
        return positions
    }
}

private struct GraphViewport: Equatable, Sendable {
    let size: CGSize
    let offset: CGPoint
    let center: CGPoint
    let origin: CGPoint
    let scale: Double
    /// How far the zoom goes: at least from a fifth to eight times what fits, and in a large map up to 600%.
    let zoomRange: ClosedRange<Double>

    init(bounds: CGRect, mode: StudioMode, size: CGSize, zoom: Double, offset: CGPoint) {
        self.size = size
        self.offset = offset
        let inset: CGFloat = mode == .groups ? min(202, size.width * 0.34)
            : mode == .history && size.width > 740 ? 110 : 0
        center = CGPoint(x: (size.width + inset) / 2, y: max(0, size.height - 48) / 2)
        origin = CGPoint(x: bounds.midX, y: bounds.midY)
        let fit = min(max(1, size.width - inset - 44) / bounds.width, max(1, size.height - 95) / bounds.height)
        let whole = max(0.001, min(mode == .local ? 2.7 : 1.4, fit) * (mode == .threeD ? 0.8 : 1))
        scale = whole * zoom
        zoomRange = 0.2...max(8, 6 / whole)
    }

    func point(_ point: CGPoint) -> CGPoint {
        CGPoint(x: center.x + (point.x - origin.x) * scale + offset.x,
                y: center.y + (point.y - origin.y) * scale + offset.y)
    }

    func world(_ point: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + (point.x - center.x - offset.x) / scale,
                y: origin.y + (point.y - center.y - offset.y) / scale)
    }
}

private struct GraphRenderer: Sendable {
    let scene: GraphScene
    /// Where each node of the scene is now.
    let positions: [CGPoint]
    let view: GraphViewport
    let options: ForceGraphOptions
    let isDark: Bool
    let showNeighborLinks: Bool
    let camera: ForceGraphCamera
    let spread: Double
    let depthScale: Double
    let depthField: Bool
    let newest: Set<String>
    /// The node under the pointer: it and those linked to it stand out.
    let hovered: Int?
    let connectionStart: String?
    /// The nodes of the path being looked up, in order; empty when none is.
    let path: [String]
    /// Whether every node is named, as in an exported image; otherwise only those there is room for are.
    let labelsAll: Bool

    private var ink: Color { isDark ? .white : .black }

    private struct Mark {
        let point: CGPoint
        let radius: CGFloat
        let depth: Double
        let alpha: Double
    }

    /// How each node shows, in the order of the scene.
    private var marks: [Mark] {
        scene.nodes.indices.map { index in
            let node = scene.nodes[index], position = positions[index]
            let base = (node.typeID == "function" ? 2.4 : 4.5) + Double(scene.topology.degree[index]).squareRoot() * 1.9
            if scene.mode == .threeD {
                let projected = project(position, z: scene.depths[index] * (0.15 + spread * 0.85))
                let radius = max(1.5, min(17 * max(1, view.scale), base * view.scale * options.nodeScale
                                         * pow(projected.scale, 0.5 + depthScale * 2)))
                let alpha = depthField ? min(0.92, max(0.23, projected.scale * 0.74)) : 0.86
                return Mark(point: projected.point, radius: radius, depth: projected.depth, alpha: alpha)
            }
            let local = scene.mode == .local
            let radius = local ? (index == scene.selection ? 17 : 12) * min(2.6, view.scale)
                : max(1.6, min(14 * max(1, view.scale), base * view.scale * options.nodeScale * 0.77))
            return Mark(point: view.point(position), radius: radius, depth: 0, alpha: 1)
        }
    }

    /// The node at `location`: the closest one that reaches it.
    func hit(_ location: CGPoint) -> Int? {
        var best: (index: Int, distance: Double)?
        for (index, mark) in marks.enumerated() {
            let distance = Double(hypot(mark.point.x - location.x, mark.point.y - location.y))
            if distance <= max(8, mark.radius + 3), distance < best?.distance ?? .infinity { best = (index, Double(distance)) }
        }
        return best?.index
    }

    func draw(in context: inout GraphicsContext) {
        let marks = self.marks
        let mode = scene.mode
        let focus = hovered.map { scene.topology.neighbors(of: $0) }
        let shown = CGRect(origin: .zero, size: view.size).insetBy(dx: -60, dy: -60)
        if mode == .threeD && depthField { drawFloor(in: &context) }
        else if options.showGrid { drawGrid(in: &context) }
        if mode == .groups { drawGroups(in: &context, marks: marks) }
        let pathLinks = Set(zip(path, path.dropFirst()).flatMap { ["\($0)->\($1)", "\($1)->\($0)"] })
        // 1 for the thickness there is by default.
        let thickness = (0.3 + options.lineThickness * 2.4) / 1.02
        for link in scene.links {
            let a = marks[link.source], b = marks[link.target]
            // A link whose ends are both past the same side is not seen.
            if max(a.point.x, b.point.x) < shown.minX || min(a.point.x, b.point.x) > shown.maxX
                || max(a.point.y, b.point.y) < shown.minY || min(a.point.y, b.point.y) > shown.maxY { continue }
            let selected = link.source == scene.selection || link.target == scene.selection
            if mode == .local && !selected && !showNeighborLinks { continue }
            let focused = hovered != nil && (link.source == hovered || link.target == hovered)
            var line = Path()
            line.move(to: a.point)
            line.addLine(to: b.point)
            let color = link.color ?? scene.colors[link.source]
            let stroke = focused ? scene.colors[link.source] : mode == .history ? Color.gray
                : mode == .local && selected ? Color(red: 0.055, green: 0.61, blue: 0.75) : color
            let opacity: Double = focused ? 0.85 : focus != nil ? 0.05 : selected ? (mode == .local ? 0.78 : 0.35)
                : mode == .groups || mode == .history ? 0.06 : mode == .threeD ? 0.10 : 0.18
            if !pathLinks.isEmpty, pathLinks.contains("\(link.edge.from)->\(link.edge.to)") {
                context.stroke(line, with: .color(Color.green.opacity(0.95)), lineWidth: 2.6)
                continue
            }
            let width = (selected && mode == .local ? 2.3 : focused ? 1.4 : 0.65) * thickness
            context.stroke(line, with: .color(stroke.opacity(opacity)),
                           style: StrokeStyle(lineWidth: width, dash: link.isDashed ? [4, 3] : []))
            if options.showArrows && (selected || focused) {
                arrow(from: a.point, to: b.point, width: b.radius, color: stroke, in: &context)
            }
            if options.showEdgeLabels && (selected || focused) {
                context.draw(Text(link.edge.label).font(.caption2).foregroundColor(ink.opacity(0.7)),
                             at: CGPoint(x: (a.point.x + b.point.x) / 2, y: (a.point.y + b.point.y) / 2 - 7))
            }
        }
        let order = mode == .threeD ? marks.indices.sorted { marks[$0].depth > marks[$1].depth } : Array(marks.indices)
        for index in order {
            let mark = marks[index]
            guard shown.insetBy(dx: -mark.radius * 2, dy: -mark.radius * 2).contains(mark.point) else { continue }
            draw(index, mark, isDimmed: focus.map { !$0.contains(index) } ?? false, in: &context)
        }
        for id in Set(path) {
            guard let mark = scene.index[id].map({ marks[$0] }) else { continue }
            let ring = CGRect(x: mark.point.x - mark.radius - 3.5, y: mark.point.y - mark.radius - 3.5,
                              width: 2 * (mark.radius + 3.5), height: 2 * (mark.radius + 3.5))
            context.stroke(Path(ellipseIn: ring), with: .color(Color.green), lineWidth: 2)
        }
        drawLabels(marks, focus: focus, shown: shown, in: &context)
    }

    private func draw(_ index: Int, _ mark: Mark, isDimmed: Bool, in context: inout GraphicsContext) {
        let node = scene.nodes[index]
        let local = scene.mode == .local
        let threeD = scene.mode == .threeD
        let selected = index == scene.selection || node.id == connectionStart
        let near = scene.near.contains(index)
        let localColor = selected ? Color(red: 0.055, green: 0.61, blue: 0.75)
            : near ? Color(red: 0.34, green: 0.52, blue: 0.62) : .gray
        let color: Color = scene.mode == .history ? (newest.contains(node.id) ? .green : .gray) : local ? localColor : scene.colors[index]
        let shownOpacity: Double = scene.mode == .groups && !near ? 0.25 : local && !near ? 0.30
            : scene.mode == .history ? (near ? 0.76 : newest.contains(node.id) ? 0.33 : 0.24) : threeD ? mark.alpha : 0.94
        let opacity = isDimmed ? shownOpacity * 0.22 : hovered == nil ? shownOpacity : max(shownOpacity, 0.85)
        let r = mark.radius
        let rect = CGRect(x: mark.point.x - r, y: mark.point.y - r, width: r * 2, height: r * 2)
        if !threeD {
            let halo = local ? r * 1.65 : r * 1.02
            context.fill(Path(ellipseIn: rect.insetBy(dx: -halo, dy: -halo)), with: .color(color.opacity(opacity * 0.16)))
            if local && near {
                context.fill(Path(ellipseIn: rect.insetBy(dx: -r * 0.28, dy: -r * 0.28)),
                             with: .color(color.opacity(selected ? 0.95 : 0.20)))
            }
        }
        let shape = threeD ? GraphNodeShape.circle : node.shape
        context.fill(Self.glyph(shape, rect), with: .color(color.opacity(opacity)))
        if selected {
            context.stroke(Path(ellipseIn: rect.insetBy(dx: -2, dy: -2)), with: .color(.white.opacity(0.9)), lineWidth: 2)
        }
    }

    /// The names. The node under the pointer or selected and those linked to it come first, then the largest; one that
    /// would cover another is left out. More of them show as the graph is zoomed in.
    private func drawLabels(_ marks: [Mark], focus: Set<Int>?, shown: CGRect, in context: inout GraphicsContext) {
        let mode = scene.mode, local = mode == .local
        let centers = [hovered, scene.selection].compactMap { $0 }
        let near = focus ?? (local || mode == .groups || mode == .history ? scene.near : [])
        let zoomed = min(1, max(0, (view.scale - 0.55) / 0.5))
        // Without room for its name a node still tells it when the pointer is over it; in 3D that is all there is.
        let others = options.showLabels && mode != .threeD && focus == nil
        var occupied: [CGRect] = []
        func label(_ index: Int, alpha: Double, isForced: Bool) {
            let mark = marks[index]
            guard alpha > 0.02, labelsAll || occupied.count < 220, shown.contains(mark.point) else { return }
            let title = scene.nodes[index].title
            let place = CGPoint(x: mark.point.x, y: mark.point.y + mark.radius + 10)
            // Close enough to tell whether two names touch, and far cheaper than to measure each.
            let width = Double(title.count) * 6.6
            let box = CGRect(x: Double(place.x) - width / 2 - 4, y: Double(place.y) - 7, width: width + 8, height: 15)
            guard isForced || labelsAll || !occupied.contains(where: { $0.intersects(box) }) else { return }
            occupied.append(box)
            let isMain = isForced || near.contains(index)
            let caption = Text(title).font(.system(size: 11, weight: isMain ? .semibold : .medium))
                .foregroundColor(ink.opacity(alpha))
            if local || (isMain && hovered != nil) {
                let measured = context.resolve(caption).measure(in: .init(width: 250, height: 24))
                let plate = CGRect(x: Double(place.x) - Double(measured.width) / 2 - 4, y: Double(place.y) - 7,
                                   width: Double(measured.width) + 8, height: 15)
                context.fill(Path(roundedRect: plate, cornerRadius: 4), with: .color(Color(white: isDark ? 0.16 : 0.95).opacity(0.90)))
            }
            context.draw(caption, at: place)
        }
        for index in Set(centers) where hovered != nil || mode != .threeD { label(index, alpha: 1, isForced: true) }
        for index in scene.byDegree where !centers.contains(index) {
            if labelsAll || near.contains(index) { label(index, alpha: 1, isForced: false) }
        }
        guard others, !labelsAll else { return }
        for index in scene.byDegree where !centers.contains(index) && !near.contains(index) {
            let isHub = marks[index].radius >= 9
            label(index, alpha: isHub ? max(0.75, zoomed) : zoomed * 0.85, isForced: false)
        }
    }

    private func drawGroups(in context: inout GraphicsContext, marks: [Mark]) {
        let groups = Dictionary(grouping: marks.indices, by: { scene.nodes[$0].moduleName })
        for name in groups.keys.sorted() {
            guard let members = groups[name], let first = members.first else { continue }
            let color = scene.colors[first]
            let points = ForceGraphGeometry.blobCore(members.map { marks[$0].point })
            let blob = ForceGraphGeometry.blobPath(around: points, padding: max(8, min(22 * max(1, view.scale), 36 * view.scale)))
            context.fill(blob, with: .color(color.opacity(isDark ? 0.14 : 0.075)))
            context.stroke(blob, with: .color(color.opacity(0.46)), lineWidth: 1)
            let box = blob.boundingRect
            context.draw(Text(name).font(.system(size: 11, weight: .semibold)).foregroundColor(color),
                         at: CGPoint(x: box.midX, y: box.minY - 9))
        }
    }

    private func project(_ point: CGPoint, z: Double) -> (point: CGPoint, scale: Double, depth: Double) {
        let extent = max(view.size.width * 0.1 / view.scale, max(scene.bounds.width, scene.bounds.height) * 0.45)
        let p = camera.project(x: point.x - view.origin.x, y: point.y - view.origin.y, z: z, extent: extent)
        return (CGPoint(x: view.center.x + view.offset.x + p.x * view.scale,
                        y: view.center.y + view.offset.y + p.y * view.scale), p.scale, p.depth)
    }

    private func drawFloor(in context: inout GraphicsContext) {
        let span = max(scene.bounds.width, scene.bounds.height) * 0.63
        let origin = view.origin
        let floor = span * 0.72
        var grid = Path()
        for index in -5...5 {
            let t = Double(index) * span / 5
            grid.move(to: project(CGPoint(x: origin.x + t, y: origin.y + floor), z: -span).point)
            grid.addLine(to: project(CGPoint(x: origin.x + t, y: origin.y + floor), z: span).point)
            grid.move(to: project(CGPoint(x: origin.x - span, y: origin.y + floor), z: t).point)
            grid.addLine(to: project(CGPoint(x: origin.x + span, y: origin.y + floor), z: t).point)
        }
        context.stroke(grid, with: .color(ink.opacity(0.075)), lineWidth: 0.65)
        let origin2D = CGPoint(x: 30, y: view.size.height - 67)
        for (name, x, y, z, color) in [("X", 16.0, 0.0, 0.0, Color.red),
                                       ("Y", 0, -16, 0, .green), ("Z", 0, 0, 16, .blue)] {
            let vector = camera.project(x: x, y: y, z: z, extent: 1000)
            let end = CGPoint(x: origin2D.x + vector.x, y: origin2D.y + vector.y)
            var axis = Path()
            axis.move(to: origin2D)
            axis.addLine(to: end)
            context.stroke(axis, with: .color(color), lineWidth: 1)
            context.draw(Text(name).font(.system(size: 7)).foregroundColor(color), at: end)
        }
    }

    private func drawGrid(in context: inout GraphicsContext) {
        var grid = Path()
        for x in stride(from: 12.0, to: view.size.width, by: 25) {
            grid.move(to: CGPoint(x: x, y: 0)); grid.addLine(to: CGPoint(x: x, y: view.size.height))
        }
        for y in stride(from: 12.0, to: view.size.height, by: 25) {
            grid.move(to: CGPoint(x: 0, y: y)); grid.addLine(to: CGPoint(x: view.size.width, y: y))
        }
        context.stroke(grid, with: .color(ink.opacity(0.04)), lineWidth: 0.5)
    }

    private func arrow(from: CGPoint, to: CGPoint, width: Double, color: Color, in context: inout GraphicsContext) {
        let angle: Double = atan2(Double(to.y - from.y), Double(to.x - from.x))
        let end = CGPoint(x: to.x - width * cos(angle), y: to.y - width * sin(angle))
        var head = Path()
        head.move(to: end)
        head.addLine(to: CGPoint(x: end.x - 6 * cos(angle - 0.4), y: end.y - 6 * sin(angle - 0.4)))
        head.addLine(to: CGPoint(x: end.x - 6 * cos(angle + 0.4), y: end.y - 6 * sin(angle + 0.4)))
        head.closeSubpath()
        context.fill(head, with: .color(color))
    }

    private static func glyph(_ shape: GraphNodeShape, _ rect: CGRect) -> Path {
        switch shape {
        case .circle: Path(ellipseIn: rect)
        case .square: Path(roundedRect: rect, cornerRadius: min(4, rect.width / 8))
        case .diamond, .hexagon, .triangle:
            polygon(sides: shape == .diamond ? 4 : shape == .hexagon ? 6 : 3, rect: rect)
        }
    }

    private static func polygon(sides: Int, rect: CGRect) -> Path {
        var path = Path()
        for index in 0..<sides {
            let angle = 2 * Double.pi * Double(index) / Double(sides) - Double.pi / 2
            let vertex = CGPoint(x: rect.midX + cos(angle) * rect.width / 2, y: rect.midY + sin(angle) * rect.height / 2)
            if index == 0 { path.move(to: vertex) } else { path.addLine(to: vertex) }
        }
        path.closeSubpath()
        return path
    }
}
