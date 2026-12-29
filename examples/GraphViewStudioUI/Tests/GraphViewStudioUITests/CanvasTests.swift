import Foundation
import Testing
@testable import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif
@testable import GraphViewStudioUI

/// The zoom, the movement and the filters of the canvases.
@MainActor
struct CanvasTests {
    private func sample(_ defaults: UserDefaults? = nil) -> StudioWorkspaceStore {
        let store = StudioWorkspaceStore(defaults: defaults ?? UserDefaults(suiteName: "canvas-tests-\(UUID().uuidString)")!)
        store.loadBuiltInSample()
        #expect(store.lastError == nil)
        return store
    }

    private func isClose(_ a: CGPoint, _ b: CGPoint, within tolerance: Double = 0.0001) -> Bool {
        Double(hypot(a.x - b.x, a.y - b.y)) < tolerance
    }

    // MARK: Zoom

    @Test func zoomingKeepsWhatIsUnderThePointer() {
        let store = sample()
        let center = CGPoint(x: 400, y: 300), pointer = CGPoint(x: 610, y: 95)
        (store.panX, store.panY) = (35, -20)
        /// What the canvas shows at the pointer, before the scale that fits the graph.
        func underPointer() -> CGPoint {
            CGPoint(x: (pointer.x - center.x - store.panX) / store.zoom, y: (pointer.y - center.y - store.panY) / store.zoom)
        }
        let before = underPointer()
        for factor in [1.08, 1.4, 0.3, 2] {
            store.zoomCanvas(by: factor, around: pointer, center: center, range: 0.2...8)
            #expect(isClose(underPointer(), before))
        }
        store.zoomCanvas(by: 1000, around: pointer, center: center, range: 0.2...8)
        #expect(store.zoom == 8)
        #expect(isClose(underPointer(), before))
        let pan = CGPoint(x: store.panX, y: store.panY)
        store.zoomCanvas(by: 2, around: pointer, center: center, range: 0.2...8)
        #expect(CGPoint(x: store.panX, y: store.panY) == pan, "past the limit nothing moves")
    }

    @Test func theWheelZoomsInUpwardsAndAFastTurnDoesNotJump() {
        func factor(_ delta: Double, precise: Bool) -> Double {
            WheelStroke(deltaX: 0, deltaY: delta, isPrecise: precise, command: false, location: .zero).zoomFactor
        }
        for precise in [true, false] {
            #expect(factor(1, precise: precise) > 1)
            #expect(factor(-1, precise: precise) < 1)
            #expect(abs(factor(3, precise: precise) * factor(-3, precise: precise) - 1) < 0.0001)
            #expect(factor(500, precise: precise) < 2)
        }
    }

    @Test func aDiagramThatScrollsZoomsAroundThePointer() {
        let scroller = CanvasScroller(visible: CGRect(x: 300, y: 200, width: 500, height: 400))
        let pointer = CGPoint(x: 120, y: 340), margin = CGPoint(x: 12, y: 60)
        let place = CGPoint(x: 300 + pointer.x - margin.x, y: 200 + pointer.y - margin.y)
        scroller.zoom(by: 1.5, around: pointer, fixedPoint: margin)
        let shown = CGPoint(x: place.x * 1.5 + margin.x - scroller.visible.minX, y: place.y * 1.5 + margin.y - scroller.visible.minY)
        #expect(isClose(shown, pointer))
        scroller.zoom(by: 0.01, around: pointer, fixedPoint: margin)
        #expect(scroller.visible.minX >= 0 && scroller.visible.minY >= 0)
    }

    @Test func aRowIsRevealedScrollingAsLittleAsItTakes() {
        let scroller = CanvasScroller(visible: CGRect(x: 0, y: 100, width: 500, height: 400))
        scroller.reveal(CGRect(x: 20, y: 200, width: 200, height: 36))
        #expect(scroller.visible.origin == CGPoint(x: 0, y: 100))
        scroller.reveal(CGRect(x: 20, y: 600, width: 200, height: 36))
        #expect(scroller.visible.maxY == 648)
        scroller.reveal(CGRect(x: 20, y: 50, width: 200, height: 36))
        #expect(scroller.visible.minY == 38)
    }

    @Test func eachModeStartsFitted() {
        let store = sample()
        store.mode = .global
        (store.zoom, store.panX) = (3, 80)
        store.mode = .memory
        #expect(store.zoom == 1 && store.panX == 0)
    }

    // MARK: Movement

    @Test(arguments: [false, true]) func theLayoutThatIsShownMovingEndsWhereTheMapHasIt(animatesSaved: Bool) async throws {
        let store = animatesSaved ? sample() : try await storeWithBranches()
        if animatesSaved { store.animateLayout() }
        let run = try #require(store.takeLayoutRun())
        let start = try #require(run.start)
        #expect(store.takeLayoutRun() == nil, "it is shown once")
        let topology = ForceGraphTopology(nodes: store.nodes, edges: store.edges)
        let motion = GraphMotion()
        var settled: [String: CGPoint] = [:]
        motion.settled = { settled = $0 }
        motion.run(OverviewForceLayout.simulation(of: topology, nodes: store.nodes, separateGroups: false, previous: start,
                                                  movesAll: run.movesAll),
                   topology: topology, settings: store.options.forces, steps: OverviewForceLayout.steps)
        #expect(motion.isRunning)
        let first = motion.positions
        for _ in 0...OverviewForceLayout.steps { motion.step(at: Date()) }
        #expect(!motion.isRunning)
        #expect(motion.positions != first)
        #expect(!animatesSaved || store.nodes.allSatisfy(\.hasSavedPosition))
        for node in store.nodes { #expect(isClose(try #require(settled[node.id]), CGPoint(x: node.x, y: node.y))) }
    }

    @Test func nodesGlideToTheirPlaceAndNewOnesComeOutOfTheOrigin() {
        let motion = GraphMotion(), start = Date()
        motion.show(["a", "b"], at: [.zero, CGPoint(x: 10, y: 0)])
        #expect(!motion.isRunning, "the first places are taken at once")
        motion.show(["b", "c"], at: [CGPoint(x: 30, y: 0), CGPoint(x: 0, y: 50)], from: CGPoint(x: 5, y: 5), duration: 1)
        #expect(motion.positions == [CGPoint(x: 10, y: 0), CGPoint(x: 5, y: 5)])
        #expect(motion.arrivals == ["c"])
        motion.step(at: start)
        motion.step(at: start.addingTimeInterval(0.5))
        #expect(isClose(motion.positions[0], CGPoint(x: 20, y: 0)))
        #expect(motion.progress == 0.5)
        motion.step(at: start.addingTimeInterval(1.1))
        #expect(motion.positions == [CGPoint(x: 30, y: 0), CGPoint(x: 0, y: 50)])
        #expect(!motion.isRunning && motion.progress == 1)
    }

    @Test func aDraggedNodeStaysUnderThePointerAndPullsTheOthers() throws {
        let store = sample()
        let topology = ForceGraphTopology(nodes: store.nodes, edges: store.edges)
        let motion = GraphMotion()
        motion.show(topology.ids, at: store.nodes.map { CGPoint(x: $0.x, y: $0.y) })
        let link = try #require(topology.links.first)
        let before = motion.positions
        let place = CGPoint(x: before[link.source].x + 400, y: before[link.source].y + 300)
        motion.drag(link.source, to: place, topology: topology, settings: .init(), pinned: [])
        for _ in 0..<60 { motion.step(at: Date()) }
        #expect(motion.isSimulating, "it goes on while the node is held")
        #expect(isClose(motion.positions[link.source], place))
        #expect(!isClose(motion.positions[link.target], before[link.target], within: 5))
        motion.drop(link.source, stays: true)
        for _ in 0..<2000 where motion.isRunning { motion.step(at: Date()) }
        #expect(!motion.isRunning)
        #expect(isClose(motion.positions[link.source], place))
    }

    @Test func whereTheNodesComeToRestDoesNotEditTheMapNorMoveSavedOnes() throws {
        let store = sample()
        let saved = store.nodes[0].id
        store.moveNode(id: saved, to: 11, y: 22)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("rest-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try store.saveMap(to: url)
        store.adoptLayout(Dictionary(uniqueKeysWithValues: store.nodes.map { ($0.id, CGPoint(x: 500, y: 600)) }), groups: false)
        #expect(store.nodes[0].x == 11 && store.nodes[0].y == 22)
        #expect(store.nodes.dropFirst().allSatisfy { $0.hasSavedPosition || ($0.x == 500 && $0.y == 600) })
        #expect(!store.isEdited)
    }

    // MARK: Options

    @Test func linkTypesAndNodesWithoutLinksAreHidden() throws {
        let store = sample()
        store.mode = .global
        let type = try #require(store.linkTypeCounts.first)
        #expect(store.linkTypeCounts.reduce(0) { $0 + $1.count } == store.edges.count)
        store.toggleHiddenLinkType(type.id)
        #expect(!store.visibleEdges.contains { $0.typeID == type.id })
        #expect(store.visibleNodes.count == store.nodes.count)
        store.options.hiddenLinkTypes = Set(store.linkTypeCounts.map(\.id))
        store.options.showOrphans = false
        #expect(store.visibleNodes.isEmpty)
        store.options.hiddenLinkTypes = []
        let linked = Set(store.edges.flatMap { [$0.from, $0.to] })
        #expect(Set(store.visibleNodes.map(\.id)) == linked)
    }

    @Test func aNodeKeepsItsColorWhenItsSymbolOrItsNameChanges() throws {
        let store = sample()
        let id = store.nodes[0].id
        func node() throws -> DomainNodeSummary { try #require(store.nodes.first { $0.id == id }) }
        store.updateNodeAppearance(id: id, colorHex: "#123456")
        let color = try node().colorOverride
        #expect(color == NodeAppearance.color(from: "#123456"))
        store.updateNodeAppearance(id: id, symbolName: "bolt.fill")
        #expect(try node().symbolName == "bolt.fill")
        #expect(try node().colorOverride == color)
        store.updateNode(id: id, title: "Other", module: "UI", documentation: "")
        #expect(try node().title == "Other" && node().colorOverride == color && node().symbolName == "bolt.fill")
    }

    @Test func thePanelsStayAsTheyWereLeft() {
        let defaults = UserDefaults(suiteName: "panels-\(UUID().uuidString)")!
        let store = sample(defaults)
        #expect(store.showNavigation && store.showInspector)
        store.showInspector = false
        let reopened = sample(defaults)
        #expect(reopened.showNavigation && !reopened.showInspector)
    }

    // MARK: Tree

    @Test func theDetailsOfATreeRowFollowTheSelection() async throws {
        let store = try await storeWithBranches()
        store.mode = .tree
        let root = try #require(store.sourceFlowTree.triggers.first { $0.title.contains("open") }?.id)
        store.selectTreeRoot(root)
        let rows = store.sourceFlowTree.rows(from: root)
        store.selectTreeRow(rows[0])
        #expect(store.inspectedTreeRow?.id == rows[0].id)
        let trigger = store.sourceFlowTree.details(of: rows[0])
        #expect(trigger.kind == "Trigger")
        #expect(trigger.sections.map(\.title) == ["Trigger", "Flow"])

        let condition = try #require(rows.first { $0.kind == .condition })
        store.selectTreeRow(condition)
        #expect(store.selectedNodeID == root, "a condition leaves the function selected")
        let details = store.sourceFlowTree.details(of: condition)
        #expect(details.sections.map(\.title) == ["Condition", "Branches", "Calls in the condition"])
        #expect(details.sections[1].lines.map(\.text) == ["then", "else"])
        #expect(details.location?.contains(".swift:") == true)

        let branch = try #require(rows.first { $0.kind == .branch })
        #expect(store.sourceFlowTree.details(of: branch).sections.last?.lines.first?.text.contains("first") == true)

        store.selectedNodeID = store.nodes.first { $0.id != root }?.id
        #expect(store.inspectedTreeRow == nil, "another selection takes the details")
    }

    private func storeWithBranches() async throws -> StudioWorkspaceStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tree-\(UUID().uuidString)")
        let sources = folder.appendingPathComponent("Sources/App")
        try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try """
        struct Door {
            func open() { if ready() { first() } else { second() } }
            func ready() -> Bool { true }
            func first() {}
            func second() {}
        }
        """.write(to: sources.appendingPathComponent("Door.swift"), atomically: true, encoding: .utf8)
        let store = StudioWorkspaceStore(defaults: UserDefaults(suiteName: "tree-tests-\(UUID().uuidString)")!)
        store.verifiesCallsWithCompiler = false
        store.startAnalysis(of: folder, regenerating: false)
        for _ in 0..<500 where store.isAnalyzing { try await Task.sleep(for: .milliseconds(20)) }
        store.adoptAnalysis(selection: store.mapSelection)
        #expect(store.lastError == nil)
        return store
    }
}
