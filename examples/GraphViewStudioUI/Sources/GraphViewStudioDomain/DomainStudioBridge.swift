import Foundation
import CoreGraphics

public struct DomainNodeSummary: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let moduleName: String
    public let typeID: String
    public let typeName: String
    public let filePath: String
    public let line: Int?
    public let documentation: String
    public let color: DomainColor
    public let colorOverride: DomainColor?
    public let symbolName: String
    public let shape: GraphNodeShape
    public let hasSavedPosition: Bool
    public var x: Double
    public var y: Double

    public init(
        id: String,
        title: String,
        subtitle: String,
        moduleName: String,
        typeID: String,
        typeName: String,
        filePath: String,
        line: Int?,
        documentation: String,
        color: DomainColor,
        symbolName: String,
        x: Double,
        y: Double,
        shape: GraphNodeShape = .circle,
        colorOverride: DomainColor? = nil,
        hasSavedPosition: Bool = false
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.moduleName = moduleName
        self.typeID = typeID
        self.typeName = typeName
        self.filePath = filePath
        self.line = line
        self.documentation = documentation
        self.color = color
        self.colorOverride = colorOverride
        self.symbolName = symbolName
        self.shape = shape
        self.hasSavedPosition = hasSavedPosition
        self.x = x
        self.y = y
    }
}

public struct DomainEdgeSummary: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { "\(from)->\(to)::\(label)" }
    public let from: String
    public let to: String
    public let label: String
    /// The id of its ``DomainLinkTypeCount``.
    public let typeID: String

    public init(from: String, to: String, label: String, typeID: String = "calls") {
        self.from = from
        self.to = to
        self.label = label
        self.typeID = typeID
    }
}

/// A type of link the map uses, how it is drawn, and how many links have it.
public struct DomainLinkTypeCount: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let color: DomainColor?
    public let isDashed: Bool
    public let count: Int
}

/// A path between two nodes over the map's links.
public struct DomainGraphPath: Equatable, Sendable {
    /// From the start to the end, both included.
    public let nodes: [String]
    /// Whether every link is followed from its source to its target; `false` when only a path that ignores
    /// direction exists.
    public let followsDirection: Bool

    public var hops: Int { nodes.count - 1 }
}

/// A connection of a node as the connection editor lists it; pass it back to edit or remove it.
public struct DomainConnectionSummary: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { "\(from)->\(to)::\(label ?? "")::\(sourcePort ?? "")::\(targetPort ?? "")" }
    public let from: String
    public let to: String
    public let label: String?
    public let sourcePort: String?
    public let targetPort: String?

    init(_ edge: ProjectMap.Edge) {
        from = edge.from
        to = edge.to
        label = edge.label
        sourcePort = edge.sourcePort
        targetPort = edge.targetPort
    }

    fileprivate func matches(_ edge: ProjectMap.Edge) -> Bool {
        edge.from == from && edge.to == to && edge.label == label
            && edge.sourcePort == sourcePort && edge.targetPort == targetPort
    }
}

public struct DomainTypeCount: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let count: Int
    public let symbol: String?

    public init(id: String, name: String, count: Int, symbol: String?) {
        self.id = id
        self.name = name
        self.count = count
        self.symbol = symbol
    }
}

public struct DomainMapStats: Equatable, Sendable {
    public let totalNodes: Int
    public let totalEdges: Int
    public let fileCount: Int
    public let functionCount: Int
    public let moduleCount: Int
    public let declarations: Int
    public let callLinks: Int
    public let ambiguousCallLinks: Int
    public let caption: String

    public init(
        totalNodes: Int,
        totalEdges: Int,
        fileCount: Int,
        functionCount: Int,
        moduleCount: Int,
        declarations: Int = 0,
        callLinks: Int = 0,
        ambiguousCallLinks: Int = 0,
        caption: String = ""
    ) {
        self.totalNodes = totalNodes
        self.totalEdges = totalEdges
        self.fileCount = fileCount
        self.functionCount = functionCount
        self.moduleCount = moduleCount
        self.declarations = declarations
        self.callLinks = callLinks
        self.ambiguousCallLinks = ambiguousCallLinks
        self.caption = caption
    }

    public static let empty = DomainMapStats(totalNodes: 0, totalEdges: 0, fileCount: 0, functionCount: 0, moduleCount: 0)
}

public struct DomainProjectSnapshot: Equatable, Sendable {
    public let projectName: String
    public let fileURL: URL?
    public let isEdited: Bool
    public let nodes: [DomainNodeSummary]
    public let edges: [DomainEdgeSummary]
    public let modules: [String]
    public let typeCounts: [DomainTypeCount]
    public let linkTypeCounts: [DomainLinkTypeCount]
    public let stats: DomainMapStats

    public init(
        projectName: String,
        fileURL: URL?,
        isEdited: Bool,
        nodes: [DomainNodeSummary],
        edges: [DomainEdgeSummary],
        modules: [String],
        typeCounts: [DomainTypeCount],
        linkTypeCounts: [DomainLinkTypeCount] = [],
        stats: DomainMapStats
    ) {
        self.projectName = projectName
        self.fileURL = fileURL
        self.isEdited = isEdited
        self.nodes = nodes
        self.edges = edges
        self.modules = modules
        self.typeCounts = typeCounts
        self.linkTypeCounts = linkTypeCounts
        self.stats = stats
    }
}

public struct DomainNodeTypeAppearance: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let colorHex: String?
    public let shape: GraphNodeShape
    public let symbol: String?
}

public enum DomainStudioSample: String, CaseIterable, Identifiable, Sendable {
    case architectureDemo = "Architecture Demo"
    case blankMap = "New Empty Map"

    public var id: String { rawValue }
}

@MainActor
public final class DomainStudioSession {
    private var document: StudioMapDocument
    private var explorer: DomainReferenceExplorer?
    private var flowTree: DomainFlowTree?
    private var sourceUserFlow: UserFlow?
    public private(set) var plannedFlow = FlowDesign()
    private var showAllNodes: Bool = false

    public init() {
        self.document = StudioMapDocument.newMap()
    }

    public func newEmptyMap() -> DomainProjectSnapshot {
        document = StudioMapDocument.newMap()
        showAllNodes = true
        return makeSnapshot()
    }

    public func loadSwiftFolder(at url: URL) throws -> DomainProjectSnapshot {
        let source = SwiftCodeGraphSource(directory: url)
        let graphDoc = try source.load()
        let map = try ProjectMap(document: graphDoc)
        document = try StudioMapDocument.generated(map)
        showAllNodes = false
        return makeSnapshot()
    }

    public func loadMarkdownFolder(at url: URL) throws -> DomainProjectSnapshot {
        let source = MarkdownNotesGraphSource(folder: url)
        let graphDoc = try source.load()
        let map = try ProjectMap(document: graphDoc)
        document = try StudioMapDocument.generated(map)
        showAllNodes = true
        return makeSnapshot()
    }

    public func openJSONMap(at url: URL) throws -> DomainProjectSnapshot {
        document = try StudioMapDocument.open(at: url)
        showAllNodes = false
        return makeSnapshot()
    }

    public func saveMap(to url: URL) throws -> DomainProjectSnapshot {
        try document.save(to: url)
        return makeSnapshot()
    }

    public func loadBuiltInSample() throws -> DomainProjectSnapshot {
        let doc = StudioMapDocument.newMap()
        let appID = try doc.addNode(title: "StudioApp", module: "App", documentation: "Application entry point and scene configuration.", colorHex: "#3478F6", symbolName: "macwindow")
        let workspaceID = try doc.addNode(title: "WorkspaceShellView", module: "UI", documentation: "Primary split view hosting sidebar, canvas, and inspector.", colorHex: "#3478F6", symbolName: "sidebar.left")
        let canvasID = try doc.addNode(title: "ForceGraphCanvas", module: "Canvas", documentation: "Interactive vector canvas for nodes and Bezier edges.", colorHex: "#9B51E0", symbolName: "circle.hexagongrid")
        let inspectorID = try doc.addNode(title: "InspectorView", module: "UI", documentation: "Editable node properties and incoming/outgoing links.", colorHex: "#3478F6", symbolName: "sidebar.right")
        let storeID = try doc.addNode(title: "StudioWorkspaceStore", module: "State", documentation: "Observable state container driving SwiftUI and AtomicUI.", colorHex: "#2ECC71", symbolName: "cube.fill")
        let parserID = try doc.addNode(title: "SwiftCodeGraphSource", module: "Domain", documentation: "Parses Swift folders with SwiftSyntax into a GraphDocument.", colorHex: "#F5A623", symbolName: "cpu")

        try doc.moveNode(appID, to: CGPoint(x: 90, y: 170))
        try doc.moveNode(workspaceID, to: CGPoint(x: 310, y: 110))
        try doc.moveNode(canvasID, to: CGPoint(x: 540, y: 70))
        try doc.moveNode(inspectorID, to: CGPoint(x: 540, y: 200))
        try doc.moveNode(storeID, to: CGPoint(x: 310, y: 260))
        try doc.moveNode(parserID, to: CGPoint(x: 90, y: 310))

        try doc.connect(from: appID, to: workspaceID, label: "hosts")
        try doc.connect(from: appID, to: storeID, label: "owns")
        try doc.connect(from: workspaceID, to: canvasID, label: "embeds")
        try doc.connect(from: workspaceID, to: inspectorID, label: "embeds")
        try doc.connect(from: canvasID, to: storeID, label: "reads")
        try doc.connect(from: inspectorID, to: storeID, label: "mutates")
        try doc.connect(from: storeID, to: parserID, label: "scans")

        document = doc
        showAllNodes = true
        return makeSnapshot()
    }

    public func setShowAllNodes(_ value: Bool) -> DomainProjectSnapshot {
        showAllNodes = value
        return makeSnapshot()
    }

    public func addNode(title: String, module: String, documentation: String, colorHex: String? = nil) throws -> (id: String, snapshot: DomainProjectSnapshot) {
        let id = try document.addNode(title: title, module: module, documentation: documentation, colorHex: colorHex)
        return (id, makeSnapshot())
    }

    /// Changes what a node says; how it looks stays.
    public func updateNode(id: String, title: String, module: String, documentation: String) throws -> DomainProjectSnapshot {
        let node = document.map.nodes.first { $0.id == id }
        try document.updateNode(id, title: title, module: module, documentation: documentation,
                                colorHex: node?.colorHex, symbolName: node?.symbolName)
        return makeSnapshot()
    }

    /// Changes the color of a node, its symbol, or both.
    public func updateAppearance(id: String, colorHex: String? = nil, symbolName: String? = nil) throws -> DomainProjectSnapshot {
        try document.updateAppearance(id, colorHex: colorHex, symbolName: symbolName)
        return makeSnapshot()
    }

    public func moveNode(id: String, x: Double, y: Double) throws -> DomainProjectSnapshot {
        try document.moveNode(id, to: CGPoint(x: x, y: y))
        return makeSnapshot()
    }

    public func connect(from sourceID: String, to targetID: String, label: String) throws -> DomainProjectSnapshot {
        try document.connect(from: sourceID, to: targetID, label: label)
        return makeSnapshot()
    }

    public func deleteNode(id: String) throws -> DomainProjectSnapshot {
        try document.removeNode(id)
        return makeSnapshot()
    }

    public func connections(for id: String) -> [DomainConnectionSummary] {
        document.map.edges.filter { $0.kind != .contains && ($0.from == id || $0.to == id) }.map(DomainConnectionSummary.init)
    }

    public func removeConnection(_ connection: DomainConnectionSummary) throws -> DomainProjectSnapshot {
        try document.removeConnection(try edge(matching: connection))
        return makeSnapshot()
    }

    public func updateConnection(_ connection: DomainConnectionSummary, from: String, to: String, label: String) throws -> DomainProjectSnapshot {
        try document.updateConnection(try edge(matching: connection), from: from, to: to, label: label)
        return makeSnapshot()
    }

    private func edge(matching connection: DomainConnectionSummary) throws -> ProjectMap.Edge {
        guard let edge = document.map.edges.first(where: { $0.kind != .contains && connection.matches($0) }) else {
            throw ProjectMap.MapError.invalid("The selected connection no longer exists.")
        }
        return edge
    }

    /// Writes the open map in the neutral JSON format, the one `JSONGraphSource` reads back.
    public func exportGraph(to url: URL) throws {
        try JSONGraphSource.export(GraphDocument(map: document.map), to: url)
    }

    /// The shortest path between two nodes over the map's links, containment left out.
    public func shortestPath(from start: String, to end: String) -> DomainGraphPath? {
        let links = document.map.edges.filter { $0.kind != .contains }.map { (from: $0.from, to: $0.to) }
        guard let path = GraphPathFinder.shortestPath(from: start, to: end, links: links) else { return nil }
        return DomainGraphPath(nodes: path.nodes, followsDirection: path.followsDirection)
    }

    /// Opens the node's source file in Xcode at its declaration's line.
    public func openInXcode(nodeID: String) throws {
        guard let node = document.map.nodes.first(where: { $0.id == nodeID }),
              let file = SourceOpener.fileURL(for: node.path, project: document.map.project,
                                              sourceDirectory: document.map.sourceDirectory)
        else { throw ProjectMap.MapError.invalid("This node has no source file to open.") }
        sourceOpener.run(SourceOpener.arguments(file: file, line: node.line))
    }

    private var sourceOpener = SourceOpener()


    public var nodeTypes: [DomainNodeTypeAppearance] {
        document.map.resolvedNodeTypes.map {
            DomainNodeTypeAppearance(id: $0.id, name: $0.name, colorHex: $0.colorHex, shape: $0.shape, symbol: $0.symbol)
        }
    }

    public func updateNodeType(_ id: String, colorHex: String?, shape: GraphNodeShape, symbol: String?) throws -> DomainProjectSnapshot {
        try document.updateNodeType(id, colorHex: colorHex, shape: shape, symbol: symbol)
        return makeSnapshot()
    }

    public func setNodeType(_ nodeID: String, to typeID: String) throws -> DomainProjectSnapshot {
        try document.setNodeType(nodeID, to: typeID)
        return makeSnapshot()
    }

    public func canAddPort(to nodeID: String) -> Bool {
        document.map.nodes.contains { $0.id == nodeID }
    }

    public func ports(for nodeID: String) -> [String] {
        document.map.nodes.first { $0.id == nodeID }?.properties?[CardPortLayout.portsProperty] ?? []
    }

    public func addPort(to nodeID: String, named name: String) throws -> DomainProjectSnapshot {
        guard canAddPort(to: nodeID) else { throw ProjectMap.MapError.invalid("This map or node is not editable.") }
        _ = try document.addPort(to: nodeID, named: name)
        return makeSnapshot()
    }

    public func referenceExplorer() -> DomainReferenceExplorer {
        if let explorer { return explorer }
        let display = ProjectGraphDisplay(map: document.map)
        let nodes = display.referenceNodes.map { Self.summarize($0, display: display) }
        let result = DomainReferenceExplorer(nodes: nodes, map: document.map, files: display.fileByPath)
        explorer = result
        return result
    }

    public func sourceFlowTree() -> DomainFlowTree {
        if let flowTree { return flowTree }
        let result = DomainFlowTree(map: document.map)
        flowTree = result
        return result
    }

    public func historyTimeline() -> ForceGraphTimeline {
        let result = MapTimeline.keys(for: document.map, mapURL: document.url)
        return ForceGraphTimeline(keys: result.keys, isDate: result.isDate)
    }

    public func resetPlannedFlow() { plannedFlow = FlowDesign() }

    public func restorePlannedFlow(_ design: FlowDesign) { plannedFlow = design }

    /// A simulator over the flow as the Flow mode shows it now: the code's interactions plus everything planned.
    public func makeFlowSimulator() -> DomainFlowSimulator {
        DomainFlowSimulator(design: plannedFlow, flow: combinedUserFlow())
    }

    // MARK: Analysis

    /// Whether analyses verify calls with the compiler (it builds the package; can be slow). Kept across launches.
    public var verifiesCallsWithCompiler: Bool {
        get { CallVerificationPreference.isEnabled(in: UserDefaults.standard) }
        set { CallVerificationPreference.setEnabled(newValue, in: UserDefaults.standard) }
    }

    public private(set) var isAnalyzing = false
    public private(set) var analysisProgress = ""
    /// Whether the analysis running now is at its compiler step, which ``skipCompilerStep()`` stops.
    public var isVerifyingCalls: Bool { compilerControl != nil }

    private var compilerControl: CompilerStepControl?
    private var scanCache = SwiftScanCache()
    private var sourceWatcher: SourceWatcher?
    private var sourcesChangedHandler: (() -> Void)?

    public func skipCompilerStep() { compilerControl?.cancel() }

    /// First step of mapping a folder: analyzes it in the background. What the calls are worth depends on
    /// ``verifiesCallsWithCompiler``; the compiler step reports its progress and can be skipped.
    public func analyzeSwiftFolder(at url: URL) async throws -> DomainAnalysisOffer {
        guard !isAnalyzing else { throw ProjectMap.MapError.invalid("Wait for the analysis to finish.") }
        let directory = (try? ProjectMapGenerator.sourceDirectory(root: url)) ?? url.standardizedFileURL
        let provider: CallIndexProvider? = verifiesCallsWithCompiler ? IndexStoreCallIndexProvider() : nil
        let control = provider == nil ? nil : CompilerStepControl()
        compilerControl = control
        isAnalyzing = true
        analysisProgress = ""
        defer {
            isAnalyzing = false
            if compilerControl === control { compilerControl = nil }
        }
        let progress: @Sendable (String) -> Void = { [weak self] message in
            Task { @MainActor in
                guard let self, self.compilerControl === control else { return }
                self.analysisProgress = message
            }
        }
        var analysis = try await Task.detached(priority: .userInitiated) {
            try ProjectMapGenerator.analyzeSwiftDirectory(directory, callIndex: provider, control: control, progress: progress)
        }.value
        analysis.sourceDirectory = directory.path
        return DomainAnalysisOffer(analysis)
    }

    /// The map's own selection: what it left out when it was generated, or everything.
    public var mapSelection: DomainMapSelection {
        document.map.selection.map(DomainMapSelection.init) ?? .everything
    }

    public func rememberedSelection(forProjectAt path: String) -> DomainMapSelection {
        DomainMapSelection(MapSelectionStore(preferences: UserDefaults.standard).selection(forProjectAt: path))
    }

    /// Second step: builds the map of `selection` and opens it, as a new map or in place of the current one.
    public func adoptAnalysis(_ offer: DomainAnalysisOffer, selection: DomainMapSelection, asNewMap: Bool) throws -> DomainProjectSnapshot {
        let map = try ProjectMapGenerator.map(from: offer.analysis, selection: selection.selection)
        if asNewMap {
            document = try StudioMapDocument.generated(map)
        } else {
            try document.replaceWithGenerated(map)
        }
        if let path = offer.sourceDirectory {
            MapSelectionStore(preferences: UserDefaults.standard).remember(selection.selection, forProjectAt: path)
        }
        return makeSnapshot()
    }

    /// Whether the open map could be regenerated: it came from a folder of Swift sources.
    public var sourceDirectory: String? {
        guard let path = document.map.sourceDirectory,
              FileManager.default.fileExists(atPath: path) else { return nil }
        return path
    }

    /// Analyzes the open map's source folder again, parsing only what changed, and updates the map in place,
    /// keeping positions, hand-drawn nodes, styles and filters. Sources with syntax errors leave it as it was.
    /// Returns how many files were analyzed again.
    public func refreshFromSources() async throws -> Int {
        guard let folder = sourceDirectory else {
            throw ProjectMap.MapError.invalid("This map was not generated from a source folder.")
        }
        guard !isAnalyzing else { throw ProjectMap.MapError.invalid("Wait for the analysis to finish.") }
        let project = document.map.project
        let selection = document.map.selection ?? .everything
        let directory = URL(fileURLWithPath: folder, isDirectory: true)
        let provider: CallIndexProvider? = verifiesCallsWithCompiler ? IndexStoreCallIndexProvider() : nil
        let control = provider == nil ? nil : CompilerStepControl()
        compilerControl = control
        isAnalyzing = true
        analysisProgress = ""
        defer {
            isAnalyzing = false
            if compilerControl === control { compilerControl = nil }
        }
        let progress: @Sendable (String) -> Void = { [weak self] message in
            Task { @MainActor in
                guard let self, self.compilerControl === control else { return }
                self.analysisProgress = message
            }
        }
        let cache = scanCache
        let (generated, newCache, callResolution) = try await Task.detached(priority: .userInitiated) {
            var cache = cache
            let sources = try SwiftCodeGraphSource.readSources(in: directory, project: project)
            let analysis = try ProjectAnalysis.analyze(sources: sources, project: project, cache: &cache,
                                                       verifyingCallsWith: provider,
                                                       request: CallIndexRequest(sourceDirectory: directory, progress: progress,
                                                                                 isCancelled: { control?.isCancelled ?? false }))
            // What the user left out when generating stays out.
            return (try ProjectMap(document: analysis.document(for: selection)), cache, analysis.callResolution)
        }.value
        scanCache = newCache
        var replacement = generated
        replacement.sourceDirectory = folder
        replacement.selection = selection.includesEverything ? nil : selection
        replacement.callResolution = callResolution
        try document.replaceWithGenerated(document.map.updated(with: replacement))
        return newCache.lastRun.parsed
    }

    /// Calls `onChange` whenever a Swift file under the open map's source folder is created, changed or removed.
    public func watchSources(onChange: @escaping () -> Void) {
        sourcesChangedHandler = onChange
        updateSourceWatcher()
    }

    private func updateSourceWatcher() {
        let folder = sourceDirectory
        guard sourceWatcher?.directory.path != folder else { return }
        sourceWatcher?.stop()
        sourceWatcher = nil
        scanCache = SwiftScanCache()
        guard let folder, let onChange = sourcesChangedHandler else { return }
        let watcher = SourceWatcher(directory: URL(fileURLWithPath: folder, isDirectory: true)) { [weak self] _ in
            self?.sourcesChangedHandler?()
        }
        watcher.start()
        sourceWatcher = watcher
    }

    // MARK: Flow editing

    /// Changes what is planned in the Flow mode; returns the flow as the mode then shows it.
    @discardableResult
    public func editFlow(_ change: (inout FlowDesign) -> Void) -> DomainUserFlow {
        change(&plannedFlow)
        return userFlow()
    }

    /// The functions of the open map that a "Call Function" step can call.
    public func flowFunctionCatalog() -> FlowFunctionCatalog { FlowFunctionCatalog(document.map) }

    public func capturePrefab(of id: String, named name: String) -> FlowPrefab? {
        FlowPrefab.capture(id, named: name, flow: combinedUserFlow(), design: plannedFlow)
    }

    /// Inserts an independent copy of a prefab: on `host` when it is a trigger, or as its own screen.
    @discardableResult
    public func insertPrefab(_ prefab: FlowPrefab, on host: String? = nil) -> String? {
        plannedFlow.insertPrefab(prefab, on: host, screens: combinedUserFlow().screens, functions: flowFunctionCatalog())
    }

    public func librarySections(tab: FlowLibraryTab, query: String, collapsed: Set<String>,
                                prefabs: [FlowPrefab] = []) -> [FlowLibrarySection] {
        FlowLibrary.sections(tab: tab, query: query, collapsed: collapsed, prefabs: prefabs)
    }

    private func combinedUserFlow() -> UserFlow {
        let source = sourceUserFlow ?? UserFlow.build(document.map)
        sourceUserFlow = source
        return source.applying(plannedFlow)
    }

    /// - Parameter positions: The top-left corners of the cards that were moved, by screen.
    public func userFlow(hidingSourceOf hidden: Set<String> = [], positions: [String: CGPoint] = [:]) -> DomainUserFlow {
        DomainUserFlow(flow: combinedUserFlow(), design: plannedFlow, hidingSourceOf: hidden, positions: positions)
    }

    /// Puts a library item or a prefab where it was dropped; returns what was added or changed, if anything.
    public func dropFlowItem(_ item: FlowLibraryItem, on target: DomainUserFlow.DropTarget) -> String? {
        if let prefab = item.prefab {
            switch target {
            case .canvas where prefab.screenName != nil: return insertPrefab(prefab)
            case .screen(let screen) where prefab.screenName == nil: return insertPrefab(prefab, on: screen)
            default: return nil
            }
        }
        let flow = combinedUserFlow()
        switch target {
        case .canvas:
            return item.screenTemplate.map { plannedFlow.addScreen($0, avoiding: Set(flow.screens.map(\.name))) }
        case .screen(let screen):
            guard flow.screen(screen) != nil else { return nil }
            if let kind = item.eventKind {
                return plannedFlow.addEvent(to: screen, title: FlowDesign.defaultTitle(for: kind), kind: kind)
            }
            return item.stepContent.map { step in
                let event = plannedFlow.addEvent(to: screen, title: FlowDesign.defaultTitle(for: "Button"), kind: "Button")
                return plannedFlow.add(step, into: FlowDesign.Container(event: event))
            }
        case .event(let event):
            if let kind = item.eventKind { return plannedFlow.changeKind(of: event, to: kind) ? event : nil }
            guard flow.event(event) != nil, let step = item.stepContent else { return nil }
            return plannedFlow.add(step, into: FlowDesign.Container(event: event))
        case .step(let id):
            guard let step = item.stepContent, let container = plannedFlow.container(into: id) else { return nil }
            return plannedFlow.add(step, into: container)
        }
    }

    public func initiallyCollapsedFlowEvents() -> Set<String> {
        let screens = combinedUserFlow().screens
        return Set(screens.flatMap(\.events).filter { $0.sourceSteps.count > 12 }.map(\.id))
    }

    /// Adds a library item to what is selected, and says what to select next. A step goes to the end of the list the
    /// selected step opens or is in (right after a selected action with `afterStep`), else to the end of the selected
    /// trigger; with only a screen selected, it starts a new trigger there.
    public func addFlowLibraryItem(_ itemID: String, screen: String?, event: String?, step selected: String? = nil,
                                   afterStep: Bool = false) -> (screen: String?, event: String?, step: String?)? {
        guard let item = FlowLibrary.item(id: itemID) else { return nil }
        let flow = combinedUserFlow()
        if let template = item.screenTemplate {
            let id = plannedFlow.addScreen(named: template.name, avoiding: Set(flow.screens.map(\.name)))
            for event in template.events { plannedFlow.addEvent(to: id, title: event.title, kind: event.kind) }
            return (id, nil, nil)
        }
        guard let screen, flow.screen(screen) != nil else { return nil }
        if let kind = item.eventKind {
            return (screen, plannedFlow.addEvent(to: screen, title: FlowDesign.defaultTitle(for: kind), kind: kind), nil)
        }
        if let step = item.stepContent {
            guard let event else {
                let added = plannedFlow.addEvent(to: screen, title: FlowDesign.defaultTitle(for: "Button"), kind: "Button")
                return (screen, added, plannedFlow.add(step, into: FlowDesign.Container(event: added)))
            }
            guard flow.event(event) != nil else { return nil }
            if afterStep, let selected, let node = plannedFlow.node(selected), node.event == event, node.action != nil {
                return (screen, event, plannedFlow.insert(step, after: selected))
            }
            let container = selected.flatMap(plannedFlow.container(into:)).flatMap { $0.event == event ? $0 : nil }
            return (screen, event, plannedFlow.add(step, into: container ?? FlowDesign.Container(event: event)))
        }
        return nil
    }

    private static func summarize(_ node: CallMapNode, display: ProjectGraphDisplay) -> DomainNodeSummary {
        let raw = display.nodesByID[node.id]
        let typeID = raw.map { display.map.nodeType(of: $0) } ?? "node"
        let type = display.nodeTypes[typeID]
        return DomainNodeSummary(
            id: node.id, title: node.title, subtitle: node.subtitle, moduleName: node.moduleName,
            typeID: typeID, typeName: type?.name ?? typeID.capitalized, filePath: node.filePath,
            line: raw?.line, documentation: raw?.documentation ?? node.summary,
            color: node.color, symbolName: node.sfSymbolName, x: node.position.x, y: node.position.y,
            shape: type?.shape ?? .circle, colorOverride: node.colorOverride,
            hasSavedPosition: raw?.x != nil && raw?.y != nil
        )
    }

    public func makeSnapshot(hiddenTypes: Set<String> = []) -> DomainProjectSnapshot {
        explorer = nil
        flowTree = nil
        sourceUserFlow = nil
        let display = ProjectGraphDisplay(map: document.map)
        let effectiveHidden = showAllNodes ? hiddenTypes : hiddenTypes.union(display.defaultHiddenTypes)
        let result = display.graph(focusing: nil, allNodes: true, hiddenTypes: effectiveHidden)
        let rawStats = display.statistics

        let nodes = result.nodes.map { Self.summarize($0, display: display) }

        let edges: [DomainEdgeSummary] = result.edges.map { edge in
            DomainEdgeSummary(from: edge.from, to: edge.to, label: edge.label, typeID: edge.typeID)
        }

        let typeCounts: [DomainTypeCount] = display.typeCounts.map { entry in
            DomainTypeCount(id: entry.type.id, name: entry.type.name, count: entry.count, symbol: entry.type.symbol)
        }
        let linkTypeCounts = display.linkTypeCounts.map { entry in
            DomainLinkTypeCount(id: entry.type.id, name: entry.type.name,
                                color: entry.type.colorHex.flatMap(NodeAppearance.color(from:)),
                                isDashed: entry.type.dashed, count: entry.count)
        }

        let stats = DomainMapStats(
            totalNodes: document.map.nodes.count,
            totalEdges: document.map.edges.count,
            fileCount: rawStats.count(of: GraphBuiltins.file.id),
            functionCount: rawStats.count(of: GraphBuiltins.function.id),
            moduleCount: result.modules.count,
            declarations: rawStats.declarations,
            callLinks: rawStats.callLinks,
            ambiguousCallLinks: rawStats.ambiguousCallLinks,
            caption: rawStats.caption
        )

        updateSourceWatcher()

        return DomainProjectSnapshot(
            projectName: document.map.project,
            fileURL: document.url,
            isEdited: document.isEdited,
            nodes: nodes,
            edges: edges,
            modules: result.modules,
            typeCounts: typeCounts,
            linkTypeCounts: linkTypeCounts,
            stats: stats
        )
    }
}
