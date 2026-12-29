import Foundation
import Observation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

extension DomainColor {
    var uiColor: Color {
        Color(red: red, green: green, blue: blue, opacity: alpha)
    }
}

enum StudioMode: String, CaseIterable, Identifiable, Hashable, Sendable {
    case global = "Global"
    case local = "Local"
    case groups = "Groups"
    case threeD = "3D"
    case history = "History"
    case memory = "Memory"
    case tree = "Tree"
    case flow = "Flow"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .global: "circle.hexagongrid"
        case .local: "scope"
        case .groups: "rectangle.3.group"
        case .threeD: "cube.transparent"
        case .history: "clock.arrow.circlepath"
        case .flow: "point.3.connected.trianglepath.dotted"
        case .memory: "memorychip"
        case .tree: "point.topleft.down.to.point.bottomright.curvepath"
        }
    }
}

/// A layout for the canvas to show moving into place.
struct LayoutRun: Equatable {
    let revision: Int
    /// Where the nodes were before a layout that is already worked out, or `nil` to let them move from where they are.
    let start: [String: CGPoint]?
    /// Whether the nodes with a saved place moved too.
    var movesAll = false
}

enum WorkspaceSheet {
    case commandPalette
    case addNode
    case nodeType(String)
    case addPort(String)
    case save
    case exportGraph
    case exportCanvasPNG
    case flowSimulator
    /// Asks what to map of the analysis just made; `true` when it replaces the open map's sources.
    case mapSelection(regenerating: Bool)
    /// Quick Add in the Flow mode: adds a library item to what is selected.
    case flowQuickAdd
    /// Chooses a function of the map for a "Call Function" step.
    case flowFunctionPicker(step: String)
    /// Edits the project's variables as `name = value` lines.
    case flowVariables
    /// Asks for a name or a comment of something in the Flow mode.
    case flowText(FlowTextPrompt)
    /// Lists the selected node's connections to edit one, or to delete one.
    case connectionList(editing: Bool)
    case editConnection(DomainConnectionSummary)
    case addConnection
}

/// What the Flow mode asks a line of text for, with the id of what it is about.
enum FlowTextPrompt: Equatable {
    case rename(String)
    case comment(String)
    /// Saves a screen or a trigger as a prefab.
    case savePrefab(String)
    case renamePrefab(String)
}

/// What the Flow inspector tells of a screen or a trigger.
enum FlowDetailsTab: CaseIterable {
    case info, triggers, actions
}

enum FileImportKind: Sendable {
    case swiftFolder
    case markdownFolder
    case jsonMap
    /// A folder of Swift sources to regenerate the open map from.
    case regenerateFolder
}

enum StudioAppearance: String, CaseIterable, Identifiable, Sendable {
    case automatic
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: "Automatic"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    func isDark(systemIsDark: Bool) -> Bool {
        switch self {
        case .automatic: systemIsDark
        case .light: false
        case .dark: true
        }
    }
}

struct FlowActionStep: Identifiable, Hashable, Sendable {
    var id: UUID = UUID()
    var title: String
    var detail: String
    var isEnabled: Bool = true
}

struct FlowTrigger: Identifiable, Hashable, Sendable {
    var id: UUID = UUID()
    var title: String
    var eventName: String
    var steps: [FlowActionStep]
}

struct FlowScreen: Identifiable, Hashable, Sendable {
    var id: UUID = UUID()
    var name: String
    var isStartScreen: Bool = false
    var triggers: [FlowTrigger]
}

@MainActor
final class RecentMapsHistory {
    private let defaults: UserDefaults
    private let key = "GraphViewStudio.recentMaps"
    private let limit = 20

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var urls: [URL] {
        (defaults.stringArray(forKey: key) ?? []).map { URL(fileURLWithPath: $0).standardizedFileURL }
    }

    func record(_ url: URL) {
        let normalized = url.standardizedFileURL
        let recent = [normalized] + urls.filter { $0 != normalized }
        defaults.set(Array(recent.prefix(limit)).map(\.path), forKey: key)
    }

    func remove(_ url: URL) {
        let normalized = url.standardizedFileURL
        defaults.set(urls.filter { $0 != normalized }.map(\.path), forKey: key)
    }
}

@MainActor
@Observable
final class StudioWorkspaceStore {
    private let session = DomainStudioSession()
    private let recents = RecentMapsHistory()
    private let defaults: UserDefaults

    var hasOpenedProject: Bool = false
    var recentURLs: [URL] = []

    var projectName: String = "Untitled Map"
    var fileURL: URL? = nil
    var isEdited: Bool = false
    var mode: StudioMode = .global {
        didSet {
            // Each mode has its own scale: what was zoomed in one means nothing in the next.
            if mode != oldValue { (zoom, panX, panY) = (1, 0, 0) }
        }
    }
    var showAllNodes: Bool = false

    var nodes: [DomainNodeSummary] = []
    var edges: [DomainEdgeSummary] = []
    var modules: [String] = []
    var typeCounts: [DomainTypeCount] = []
    var linkTypeCounts: [DomainLinkTypeCount] = []
    var stats: DomainMapStats = .empty
    var flowScreens: [FlowScreen] = []

    var selectedNodeID: String? = nil
    var searchQuery: String = ""
    var moduleFilter: String? = nil

    var zoom: Double = 1.0
    var panX: Double = 0.0
    var panY: Double = 0.0
    var cameraYaw: Double = 0.45
    var cameraPitch: Double = 0.25
    var historyProgress: Double = 1.0
    var history: ForceGraphTimeline?
    private(set) var groupPositions: [String: CGPoint] = [:]
    var groupQuery = ""
    var traceNeighborLinks = true
    var autoRotate3D = true
    var showDepthField = true
    var spread3D = 0.56
    var cameraSpeed = 0.32
    var depthScale3D = 0.50
    var flowSelectedScreen: String?
    var flowSelectedEvent: String?
    private var flowHiddenEvents: Set<String>?
    var flowLibraryError: String?
    private var flowRevision = 0
    var options: ForceGraphOptions = ForceGraphOptions()
    /// The layout the canvas has yet to show moving into place.
    private(set) var layoutRun: LayoutRun?
    @ObservationIgnored private var shownLayoutRun = 0
    /// Changes when the canvas is asked to fit what it shows.
    private(set) var fitRevision = 0

    var showInspector: Bool {
        didSet { defaults.set(showInspector, forKey: Self.detailsVisibleKey) }
    }
    var showOptionsPopover: Bool = false
    var activeSheet: WorkspaceSheet?
    private var documentRevision = 0
    var callMapStyle: CallMapNodeStyle = .cards
    var treeRootID: String?
    var treeShowsCalls = false
    /// The row selected in Tree, and the node that was selected with it.
    private(set) var treeSelection: (row: FlowTreeRow, nodeID: String?)?
    var showStatsHUD: Bool = false
    var isDarkMode: Bool = false
    var appearance: StudioAppearance = .automatic {
        didSet {
            defaults.set(appearance.rawValue, forKey: Self.appearanceKey)
            isDarkMode = appearance.isDark(systemIsDark: systemIsDark)
        }
    }
    var showNavigation: Bool {
        didSet { defaults.set(showNavigation, forKey: Self.navigationVisibleKey) }
    }
    /// Set by the Search Nodes command; the sidebar's search field consumes it by taking focus.
    var isSearchFocused: Bool = false

    private static let appearanceKey = "GraphViewStudio.appearance"
    private static let navigationVisibleKey = "GraphViewStudioUI.navigationVisible"
    private static let detailsVisibleKey = "GraphViewStudioUI.detailsVisible"
    private var systemIsDark: Bool = false
    private var appearanceObserver: ObserverToken?
    private static var systemPrefersDark: Bool {
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
    }

    /// Lets `deinit` drop the appearance observation: the token is only ever touched from the main actor.
    private struct ObserverToken: @unchecked Sendable {
        let observer: any NSObjectProtocol
    }

    var studioCanvasColor: Color { Color(white: isDarkMode ? 0.10 : 0.925) }
    var studioPanelColor: Color { Color(white: isDarkMode ? 0.16 : 0.965) }

    var documentTitle: String {
        fileURL?.lastPathComponent ?? (hasOpenedProject ? "Untitled Map" : "GraphView Studio")
    }

    var connectionsOfSelectedNode: [DomainConnectionSummary] {
        _ = documentRevision
        guard let selectedNodeID else { return [] }
        return session.connections(for: selectedNodeID)
    }

    func moduleColor(_ module: String) -> Color {
        let light = ["#0E9BC0", "#7C5CE6", "#E8751A", "#16A34A", "#DB2F86",
                     "#2F74E6", "#C08A00", "#0D9488", "#DC3B3B", "#9A3FE0"]
        let dark = ["#22D3EE", "#A78BFA", "#FB923C", "#4ADE80", "#F472B6",
                    "#60A5FA", "#FACC15", "#2DD4BF", "#F87170", "#C084FC"]
        guard let index = referenceExplorer.modulesBySize.firstIndex(where: { $0.name == module }) else { return .gray }
        let palette = isDarkMode ? dark : light
        return NodeAppearance.rgb(from: palette[index % palette.count])?.uiColor ?? .gray
    }

    var showsSourceTree: Bool {
        mode == .tree && !treeShowsCalls && !sourceFlowTree.triggers.isEmpty
    }

    var isImportingFile: Bool = false
    var activeImportKind: FileImportKind = .swiftFolder
    var lastError: String? = nil
    var lastLoadMs: Double = 0
    var simulationLog: [String] = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        showNavigation = defaults.object(forKey: Self.navigationVisibleKey) as? Bool ?? true
        showInspector = defaults.object(forKey: Self.detailsVisibleKey) as? Bool ?? true
        let appearance = StudioAppearance(rawValue: defaults.string(forKey: Self.appearanceKey) ?? "") ?? .automatic
        let systemIsDark = Self.systemPrefersDark
        self.appearance = appearance
        self.systemIsDark = systemIsDark
        isDarkMode = appearance.isDark(systemIsDark: systemIsDark)
        recentURLs = recents.urls
        seedDefaultFlowScreens()
        // The system posts this when the user switches Light/Dark; only the automatic appearance follows it.
        let observer = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.systemIsDark = Self.systemPrefersDark
                self.isDarkMode = self.appearance.isDark(systemIsDark: self.systemIsDark)
            }
        }
        appearanceObserver = ObserverToken(observer: observer)
        loadFlowPrefabs()
        session.watchSources { [weak self] in self?.sourcesChanged() }
    }

    isolated deinit {
        if let token = appearanceObserver { DistributedNotificationCenter.default().removeObserver(token.observer) }
    }

    var backendName: String {
        #if USE_ATOMIC_UI
        return "AtomicUI"
        #else
        return "Native SwiftUI"
        #endif
    }

    var filteredNodes: [DomainNodeSummary] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let query = ExplorerSearchQuery(trimmed)
        return nodes.filter { node in
            guard !options.hiddenTypes.contains(node.typeID) else { return false }
            guard !options.hiddenModules.contains(node.moduleName) else { return false }
            let matchesModule = (moduleFilter == nil || node.moduleName == moduleFilter)
            let matchesSearch = trimmed.isEmpty
                || query.matches(node.title)
                || query.matches(node.moduleName)
                || query.matches(node.typeName)
                || query.matches(node.filePath)
            return matchesModule && matchesSearch
        }
    }

    var visibleNodes: [DomainNodeSummary] {
        let base = options.showOrphans ? filteredNodes : Self.linked(filteredNodes, by: shownEdges)
        if mode == .local, let selectedID = selectedNodeID {
            var frontier: Set<String> = [selectedID]
            var neighborhood: Set<String> = [selectedID]
            for _ in 0..<max(1, options.localDepth) {
                var next: Set<String> = []
                for edge in shownEdges {
                    if frontier.contains(edge.from) && !neighborhood.contains(edge.to) {
                        next.insert(edge.to)
                    }
                    if frontier.contains(edge.to) && !neighborhood.contains(edge.from) {
                        next.insert(edge.from)
                    }
                }
                neighborhood.formUnion(next)
                frontier = next
                if frontier.isEmpty { break }
            }
            return base.filter { neighborhood.contains($0.id) }
        }
        if mode == .history, let history {
            let shown = history.visibleIDs(at: historyTime)
            return base.filter { shown.contains($0.id) }
        }
        if mode == .groups, !groupQuery.isEmpty {
            return base.filter { Self.matchesGroupQuery(groupQuery, node: $0) }
        }
        return base
    }

    var visibleEdges: [DomainEdgeSummary] {
        let ids = Set(visibleNodes.map(\.id))
        return shownEdges.filter { ids.contains($0.from) && ids.contains($0.to) }
    }

    /// The links whose type is not hidden.
    private var shownEdges: [DomainEdgeSummary] {
        options.hiddenLinkTypes.isEmpty ? edges : edges.filter { !options.hiddenLinkTypes.contains($0.typeID) }
    }

    /// Those of `nodes` linked to another of them.
    private static func linked(_ nodes: [DomainNodeSummary], by edges: [DomainEdgeSummary]) -> [DomainNodeSummary] {
        let ids = Set(nodes.map(\.id))
        var linked: Set<String> = []
        for edge in edges where edge.from != edge.to && ids.contains(edge.from) && ids.contains(edge.to) {
            linked.insert(edge.from)
            linked.insert(edge.to)
        }
        return nodes.filter { linked.contains($0.id) }
    }

    var selectedNode: DomainNodeSummary? {
        guard let selectedNodeID else { return nil }
        if let node = nodes.first(where: { $0.id == selectedNodeID }) { return node }
        return referenceExplorer.node(selectedNodeID)
    }

    var historyTime: Double {
        guard let history else { return 0 }
        return min(history.range.upperBound, history.range.lowerBound + history.span * historyProgress)
    }

    var recentHistoryIDs: Set<String> {
        guard let history else { return [] }
        return history.newIDs(at: historyTime, window: history.span * 0.08)
    }

    func showHistory(at time: Double) {
        guard let history else { return }
        historyProgress = min(1, max(0, (time - history.range.lowerBound) / history.span))
    }

    private static func matchesGroupQuery(_ query: String, node: DomainNodeSummary) -> Bool {
        query.split(whereSeparator: \.isWhitespace).filter { $0.uppercased() != "AND" }.allSatisfy { term in
            let parts = term.split(separator: ":", maxSplits: 1)
            let content: String
            if parts.count == 2 {
                switch parts[0].lowercased() {
                case "module", "group", "tag": content = node.moduleName
                case "kind", "type": content = node.typeName
                case "path", "file": content = node.filePath
                case "name", "title": content = node.title
                default: content = "\(node.title) \(node.moduleName) \(node.filePath)"
                }
            } else {
                content = "\(node.title) \(node.moduleName) \(node.filePath)"
            }
            return content.localizedCaseInsensitiveContains(parts.last ?? term)
        }
    }

    func prepareGroups() {
        guard groupPositions.isEmpty else { return }
        groupPositions = OverviewForceLayout.positions(nodes: nodes, edges: edges, separateGroups: true, forces: options.forces)
    }

    var userFlow: DomainUserFlow {
        let key = FlowKey(document: documentRevision, flow: flowRevision, hidden: flowHiddenEvents, positions: flowPositions)
        if let builtFlow, builtFlow.key == key { return builtFlow.flow }
        let flow = session.userFlow(hidingSourceOf: collapsedFlowEvents, positions: flowPositions)
        builtFlow = (key, flow)
        return flow
    }

    /// What the diagram is built from: it is read many times while it is drawn, and built once per change.
    private struct FlowKey: Equatable {
        let document: Int
        let flow: Int
        let hidden: Set<String>?
        let positions: [String: CGPoint]
    }
    @ObservationIgnored private var builtFlow: (key: FlowKey, flow: DomainUserFlow)?

    /// Where the user left the cards of the diagram, by screen; the others go in their columns.
    private(set) var flowPositions: [String: CGPoint] = [:]

    var collapsedFlowEvents: Set<String> {
        flowHiddenEvents ?? session.initiallyCollapsedFlowEvents()
    }

    func toggleFlowActions(for id: String) {
        var hidden = collapsedFlowEvents
        if hidden.contains(id) { hidden.remove(id) }
        else { hidden.insert(id) }
        flowHiddenEvents = hidden
    }

    func selectFlow(screen: String, event: String? = nil, step: String? = nil) {
        if event != flowSelectedEvent || step != flowSelectedStep {
            // A planned step is among the actions of its trigger; anything else starts with what it is.
            if let step, FlowDesign.isPlanned(step) { flowDetailsTab = .actions }
            else if step != nil || event != nil { flowDetailsTab = .info }
        }
        flowSelectedScreen = screen
        flowSelectedEvent = event
        flowSelectedStep = step
        flowLibraryError = nil
        if let id = event, referenceExplorer.node(id) != nil { selectedNodeID = id }
        else if referenceExplorer.node(screen) != nil { selectedNodeID = screen }
    }

    /// The innermost thing selected in the Flow mode: a step, a trigger or a screen.
    var flowSelectionID: String? { flowSelectedStep ?? flowSelectedEvent ?? flowSelectedScreen }

    var flowDetailsTab: FlowDetailsTab = .info
    /// A screen the diagram is to scroll to; the diagram clears it.
    var flowRevealedScreen: String?
    /// The library item being dragged, for the diagram to show where it would go.
    @ObservationIgnored var flowDraggedItem: String?

    /// Selects a screen, a trigger or a step by its id.
    func selectFlow(id: String) {
        guard let place = userFlow.place(of: id) else { return }
        selectFlow(screen: place.screen, event: place.event, step: place.step)
    }

    /// Selects a screen and scrolls the diagram to it.
    func showFlowScreen(_ id: String) {
        selectFlow(id: id)
        flowRevealedScreen = id
    }

    func deselectFlow() {
        flowSelectedScreen = nil
        flowSelectedEvent = nil
        flowSelectedStep = nil
        flowLibraryError = nil
    }

    /// Opens a trigger of the code in the Tree mode, rooted at it.
    func openFlowEventInTree(_ id: String) {
        guard referenceExplorer.node(id) != nil else { return }
        mode = .tree
        treeShowsCalls = false
        selectTreeRoot(id)
    }

    /// The library item or the prefab (`prefab.<id>`) with this id.
    func flowLibraryItem(_ id: String) -> FlowLibraryItem? {
        FlowLibrary.item(id: id) ?? flowPrefabs.first { "prefab." + $0.id == id }?.libraryItem
    }

    /// Whether Quick Add offers an item for what is selected: screens for nothing, what a screen can hold for a
    /// screen, and steps for a trigger or a step.
    func offersFlowItem(_ item: FlowLibraryItem) -> Bool {
        if flowSelectedEvent != nil { return item.stepContent != nil }
        if flowSelectedScreen != nil { return item.screenTemplate == nil }
        return item.screenTemplate != nil
    }

    /// Adds a library item to the selection and selects what was added, so the next one goes with it.
    func addFlowLibraryItem(_ id: String, category: FlowLibraryTab, afterStep: Bool = false) {
        if let prefab = flowLibraryItem(id)?.prefab { return insertFlowPrefab(prefab) }
        guard let result = session.addFlowLibraryItem(id, screen: flowSelectedScreen, event: flowSelectedEvent,
                                                      step: flowSelectedStep, afterStep: afterStep) else {
            flowLibraryError = category == .triggers ? "Select a screen to add this trigger." : "Select a screen or a trigger to add this action."
            return
        }
        flowRevision &+= 1
        persistPlannedFlow()
        if let screen = result.screen {
            if result.event == nil { uncoverFlowScreen(screen) }
            selectFlow(screen: screen, event: result.event, step: result.step)
        }
    }

    /// Drops a library item on the diagram, at a point in its coordinates; whether it went anywhere.
    @discardableResult
    func dropFlowLibraryItem(_ id: String, at point: CGPoint) -> Bool {
        guard let item = flowLibraryItem(id), let target = userFlow.dropTarget(for: item, at: point),
              let added = session.dropFlowItem(item, on: target) else { return false }
        flowRevision &+= 1
        if case .canvas(let corner) = target { flowPositions[added] = corner }
        persistPlannedFlow()
        persistFlowPositions()
        selectFlow(id: added)
        return true
    }

    // MARK: Placing cards

    /// Moves a card of the diagram, and keeps it there.
    func moveFlowScreen(_ id: String, by offset: CGSize) {
        guard offset != .zero, let frame = userFlow.moving(id, by: offset).screens.first(where: { $0.id == id })?.frame else { return }
        flowPositions[id] = frame.origin
        persistFlowPositions()
    }

    /// Puts every card back in its column.
    func resetFlowLayout() {
        flowPositions = [:]
        persistFlowPositions()
    }

    /// Moves a screen just added off the cards the user placed where its column has it.
    private func uncoverFlowScreen(_ id: String) {
        flowRevealedScreen = id
        let flow = userFlow
        guard let frame = flow.screens.first(where: { $0.id == id })?.frame,
              flow.screens.contains(where: { $0.id != id && $0.frame.intersects(frame) }) else { return }
        flowPositions[id] = flow.freeOrigin(for: frame.size, near: frame.origin, ignoring: id)
        persistFlowPositions()
    }

    // MARK: Flow editing

    /// The step selected in the Flow mode, when one is: planned, written in the code, or the row of an Else or
    /// On Complete branch (``FlowDesign/owner(ofBranch:)``).
    var flowSelectedStep: String? = nil

    /// What is planned in the Flow mode: screens, triggers and steps drawn by hand.
    var flowDesign: FlowDesign {
        _ = documentRevision
        _ = flowRevision
        return session.plannedFlow
    }

    /// Changes what is planned in the Flow mode and keeps it with the project.
    func editFlow(_ change: (inout FlowDesign) -> Void) {
        session.editFlow(change)
        flowRevision &+= 1
        let design = flowDesign
        if let id = flowSelectedStep, design.container(into: id) == nil, FlowDesign.isPlanned(id) { flowSelectedStep = nil }
        if let event = flowSelectedEvent, !design.events.contains(where: { $0.id == event }), referenceExplorer.node(event) == nil {
            flowSelectedEvent = nil
            flowSelectedStep = nil
        }
        if let screen = flowSelectedScreen, FlowDesign.isPlanned(screen), !design.screens.contains(where: { $0.id == screen }) {
            deselectFlow()
        }
        persistPlannedFlow()
    }

    /// Whether `id` is a planned trigger or step, which can be renamed, disabled, commented and duplicated.
    func isPlannedFlowInteraction(_ id: String) -> Bool {
        let design = flowDesign
        return design.node(id) != nil || design.events.contains { $0.id == id }
    }

    /// Whether ⌘R renames the selection of the diagram.
    var canRenameFlowSelection: Bool {
        mode == .flow && flowSelectionID.map(isPlannedFlowInteraction) == true
    }

    /// Whether `id` can be deleted: what is planned, but not the row of a branch, which goes with its step.
    func canRemoveFlowItem(_ id: String) -> Bool { FlowDesign.isPlanned(id) && FlowDesign.owner(ofBranch: id) == nil }

    /// Copies a planned trigger or step with what is in it, and selects the copy.
    func duplicateFlowItem(_ id: String) {
        guard isPlannedFlowInteraction(id) else { return }
        var copy: String?
        editFlow { copy = $0.duplicate(id) }
        if let copy { selectFlow(id: copy) }
    }

    func toggleFlowItemDisabled(_ id: String) {
        guard isPlannedFlowInteraction(id) else { return }
        editFlow { $0.toggleDisabled(id) }
    }

    /// Hides or shows what a planned trigger, a step or a branch holds. What it hides is no longer selected.
    func toggleFlowItemCollapsed(_ id: String) {
        guard isPlannedFlowInteraction(id) || FlowDesign.owner(ofBranch: id) != nil else { return }
        editFlow { $0.toggleCollapsed(id) }
        if let step = flowSelectedStep, userFlow.place(of: step) == nil { selectFlow(id: id) }
    }

    /// Deletes something planned with what is in it, and selects what held it.
    func removeFlowItem(_ id: String) {
        guard canRemoveFlowItem(id) else { return }
        let place = userFlow.place(of: id)
        let parent = flowDesign.node(id)?.parent
        editFlow { $0.remove(id) }
        if flowPositions.removeValue(forKey: id) != nil { persistFlowPositions() }
        guard let place, place.screen != id else { return }
        if place.event == id { return selectFlow(screen: place.screen) }
        selectFlow(id: parent.flatMap { userFlow.place(of: $0) != nil ? $0 : nil } ?? place.event ?? place.screen)
    }

    /// Draws a link from a trigger or a step to a screen, and selects the step that opens it.
    func linkFlow(from source: String, to screen: String) {
        var step: String?
        editFlow { step = $0.connect(source, to: screen) }
        if let step { selectFlow(id: step) }
    }

    /// What `prompt` starts with.
    func flowText(for prompt: FlowTextPrompt) -> String {
        switch prompt {
        case .rename(let id):
            let design = flowDesign
            if let event = design.events.first(where: { $0.id == id }) { return event.title }
            if let screen = design.screens.first(where: { $0.id == id }) { return screen.name }
            if let name = design.presentation(of: id)?.name { return name }
            return userFlow.screens.flatMap(\.events).flatMap(\.steps).first { $0.id == id }?.title ?? ""
        case .comment(let id): return flowDesign.presentation(of: id)?.comment ?? ""
        case .savePrefab(let id):
            guard let place = userFlow.place(of: id), let screen = userFlow.screens.first(where: { $0.id == place.screen }) else { return "" }
            return screen.events.first { $0.id == id }?.title ?? screen.name
        case .renamePrefab(let id): return flowPrefabs.first { $0.id == id }?.name ?? ""
        }
    }

    /// Does what `prompt` asked the text for; what is wrong with the text, if it cannot.
    func answer(_ prompt: FlowTextPrompt, with text: String) -> String? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if case .comment(let id) = prompt {
            editFlow { $0.setComment(id, text) }
            return nil
        }
        guard !text.isEmpty else { return "Type a name." }
        switch prompt {
        case .comment: break
        case .rename(let id): editFlow { $0.rename(id, to: text) }
        case .savePrefab(let id): saveFlowPrefab(of: id, named: text)
        case .renamePrefab(let id):
            guard let prefab = flowPrefabs.first(where: { $0.id == id }) else { return nil }
            guard !flowPrefabs.contains(where: { $0.id != id && $0.name == text }) else { return "Another prefab has this name." }
            renameFlowPrefab(prefab.name, to: text)
        }
        return nil
    }

    private static let flowKeyPrefix = "GraphViewStudio.plannedFlow:"
    private static let positionsKeyPrefix = "GraphViewStudio.flowPositions:"
    private static let prefabsKey = "GraphViewStudio.flowPrefabs"

    /// The key the planned flow of the open map is kept under: its file, else its source folder; `nil` for a map
    /// that has neither, whose flow lives only until it is saved (``carryPlannedFlowToSavedKey()``).
    private var plannedFlowKey: String? {
        (fileURL?.standardizedFileURL.path ?? session.sourceDirectory)?.replacingOccurrences(of: "/", with: "\u{1F}")
    }
    private var unsavedFlowKey: String { Self.flowKeyPrefix + "unsaved" }
    private var unsavedPositionsKey: String { Self.positionsKeyPrefix + "unsaved" }

    private func persistFlowPositions() {
        let key = Self.positionsKeyPrefix + (plannedFlowKey ?? "unsaved")
        if flowPositions.isEmpty { defaults.removeObject(forKey: key) }
        else { defaults.set(flowPositions.mapValues { [Double($0.x), Double($0.y)] }, forKey: key) }
    }

    private func persistPlannedFlow() {
        if let data = try? JSONEncoder().encode(session.plannedFlow) {
            defaults.set(data, forKey: Self.flowKeyPrefix + (plannedFlowKey ?? "unsaved"))
        }
    }

    /// Replaces the planned flow by the one kept for the open map. A map without a file or sources starts empty, so
    /// another such map never inherits a flow kept under the same provisional key.
    private func restorePlannedFlow() {
        var kept: FlowDesign?
        if let key = plannedFlowKey, let data = defaults.data(forKey: Self.flowKeyPrefix + key) {
            kept = try? JSONDecoder().decode(FlowDesign.self, from: data)
        }
        defaults.removeObject(forKey: unsavedFlowKey)
        defaults.removeObject(forKey: unsavedPositionsKey)
        let places = plannedFlowKey.flatMap { defaults.dictionary(forKey: Self.positionsKeyPrefix + $0) } as? [String: [Double]]
        flowPositions = (places ?? [:]).compactMapValues { place in
            place.count == 2 && place.allSatisfy(\.isFinite) ? CGPoint(x: place[0], y: place[1]) : nil
        }
        if let kept {
            session.restorePlannedFlow(kept)
        } else {
            session.resetPlannedFlow()
        }
        flowRevision &+= 1
    }

    /// Saving a map that had no file moves its planned flow from the provisional key to the file's.
    private func carryPlannedFlowToSavedKey() {
        guard let key = plannedFlowKey else { return }
        if let places = defaults.dictionary(forKey: unsavedPositionsKey) {
            defaults.set(places, forKey: Self.positionsKeyPrefix + key)
            defaults.removeObject(forKey: unsavedPositionsKey)
        }
        guard let data = defaults.data(forKey: unsavedFlowKey) else { return }
        defaults.set(data, forKey: Self.flowKeyPrefix + key)
        defaults.removeObject(forKey: unsavedFlowKey)
    }

    /// What the selection saves as a prefab: the trigger with its steps, or the screen with its planned triggers.
    /// `nil` while a step is selected, since a prefab is never a part of a trigger.
    var flowPrefabSource: (id: String, name: String)? {
        guard flowSelectedStep == nil, let screen = userFlow.screens.first(where: { $0.id == flowSelectedScreen }) else { return nil }
        guard let flowSelectedEvent else { return (screen.id, screen.name) }
        return screen.events.first { $0.id == flowSelectedEvent }.map { ($0.id, $0.title) }
    }

    /// Saves the selected screen or trigger as a prefab, to insert it in any map.
    func saveFlowPrefab(named name: String) {
        guard let source = flowPrefabSource else {
            flowLibraryError = "Select a screen or a trigger to save as a prefab."
            return
        }
        saveFlowPrefab(of: source.id, named: name)
    }

    /// Saves a screen or a trigger as a prefab, in place of one with the same name.
    func saveFlowPrefab(of id: String, named name: String) {
        guard let prefab = session.capturePrefab(of: id, named: name) else { return }
        flowPrefabs.removeAll { $0.name == prefab.name }
        flowPrefabs.append(prefab)
        persistFlowPrefabs()
    }

    private(set) var flowPrefabs: [FlowPrefab] = []

    func loadFlowPrefabs() {
        if let data = defaults.data(forKey: Self.prefabsKey), let prefabs = try? JSONDecoder().decode([FlowPrefab].self, from: data) {
            flowPrefabs = prefabs
        } else {
            flowPrefabs = []
        }
    }

    /// The prefab to delete once the user confirms it.
    var flowPrefabPendingDeletion: String?

    func deleteFlowPrefab(named name: String) {
        flowPrefabs.removeAll { $0.name == name }
        persistFlowPrefabs()
    }

    func renameFlowPrefab(_ old: String, to new: String) {
        guard let index = flowPrefabs.firstIndex(where: { $0.name == old }) else { return }
        flowPrefabs[index].name = new
        persistFlowPrefabs()
    }

    private func persistFlowPrefabs() {
        if let data = try? JSONEncoder().encode(flowPrefabs) { defaults.set(data, forKey: Self.prefabsKey) }
    }

    /// Inserts a prefab on the selected screen (a trigger) or as a screen of its own.
    func insertFlowPrefab(_ prefab: FlowPrefab) {
        guard let id = session.insertPrefab(prefab, on: flowSelectedScreen) else {
            flowLibraryError = "Select a screen to add this trigger."
            return
        }
        flowRevision &+= 1
        persistPlannedFlow()
        if prefab.screenName != nil {
            uncoverFlowScreen(id)
            selectFlow(screen: id)
        } else {
            selectFlow(screen: flowSelectedScreen ?? id, event: id)
        }
    }

    func flowFunctionCatalog() -> FlowFunctionCatalog {
        _ = documentRevision
        return session.flowFunctionCatalog()
    }

    var referenceExplorer: DomainReferenceExplorer {
        _ = documentRevision
        return session.referenceExplorer()
    }

    var sourceFlowTree: DomainFlowTree {
        _ = documentRevision
        return session.sourceFlowTree()
    }

    func selectTreeRow(_ row: FlowTreeRow?) {
        if let id = row?.nodeID { selectedNodeID = id }
        treeSelection = row.map { ($0, selectedNodeID) }
    }

    /// The row the details are about: the one selected in Tree, until another node is selected elsewhere.
    var inspectedTreeRow: FlowTreeRow? {
        guard showsSourceTree, let treeSelection, treeSelection.nodeID == selectedNodeID else { return nil }
        return treeSelection.row
    }

    func selectTreeRoot(_ id: String) {
        treeRootID = id
        treeSelection = nil
        selectedNodeID = id
    }

    var nodeTypes: [DomainNodeTypeAppearance] {
        _ = documentRevision
        return session.nodeTypes
    }

    func ports(for id: String) -> [String] {
        _ = documentRevision
        return session.ports(for: id)
    }

    func canAddPort(to id: String) -> Bool {
        _ = documentRevision
        return session.canAddPort(to: id)
    }

    func setNodeType(_ id: String, to type: String) {
        do { apply(try session.setNodeType(id, to: type), resetSelection: false) }
        catch { lastError = error.localizedDescription }
    }

    func updateNodeType(_ id: String, colorHex: String?, shape: GraphNodeShape, symbol: String?) throws {
        apply(try session.updateNodeType(id, colorHex: colorHex, shape: shape, symbol: symbol), resetSelection: false)
    }

    func addPort(to id: String, named name: String) throws {
        apply(try session.addPort(to: id, named: name), resetSelection: false)
    }

    func saveMap(to url: URL) throws {
        apply(try session.saveMap(to: url), resetSelection: false)
        recents.record(url)
        recentURLs = recents.urls
        carryPlannedFlowToSavedKey()
        if !isEdited, let replacement = pendingReplacement {
            pendingReplacement = nil
            replacement()
        }
    }

    /// Saves over the map's own file; `false` keeps the map open, because saving failed or the save sheet took over.
    @discardableResult
    func saveMap() -> Bool {
        guard hasOpenedProject else {
            lastError = "Create or open a map before saving."
            return false
        }
        guard let fileURL else {
            activeSheet = .save
            return false
        }
        do {
            try saveMap(to: fileURL)
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    func exportGraph(to url: URL) throws {
        try session.exportGraph(to: url)
    }

    func openSelectedNodeInXcode() {
        guard hasOpenedProject, let selectedNodeID else {
            lastError = "Select a node to open in Xcode."
            return
        }
        do {
            try session.openInXcode(nodeID: selectedNodeID)
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Set by "Find Path From Selection": paths are looked up from this node until it is cleared.
    private(set) var pathStartID: String?

    /// The path from `pathStartID` to the selected node over the map's links; `nil` while none is being looked up.
    var currentPath: DomainGraphPath? {
        _ = documentRevision
        guard let pathStartID, let end = selectedNodeID, end != pathStartID else { return nil }
        return session.shortestPath(from: pathStartID, to: end)
    }

    func startPathFromSelection() {
        guard hasOpenedProject, let selectedNodeID else {
            lastError = "Select a node to find paths from."
            return
        }
        pathStartID = selectedNodeID
        showInspector = true
    }

    func clearPath() {
        pathStartID = nil
    }

    /// True while the canvas is rendered off screen for an image export, so that it leaves its controls out.
    var isExportingCanvas = false

    // MARK: Analysis

    private(set) var isAnalyzing = false
    /// Whether the analysis running now is at its compiler step, which ⌘. skips.
    private(set) var isVerifyingCalls = false
    private(set) var analysisProgress = ""
    /// What the studio is doing or just did, for the status bar ("Analyzing project…", "Sources changed: …").
    var statusCaption = ""
    /// Whether calls are verified with the compiler during analyses (it builds the package; can be slow).
    var verifiesCallsWithCompiler: Bool {
        get { session.verifiesCallsWithCompiler }
        set { session.verifiesCallsWithCompiler = newValue }
    }
    private(set) var analysisOffer: DomainAnalysisOffer?
    private(set) var analysisRegenerates = false
    /// The choice being made in the "Choose What to Map" sheet.
    var mapSelection = DomainMapSelection.everything
    private var isRefreshing = false
    private var refreshPending = false

    /// First step of mapping `url`: analyzes it in the background, then asks what to map of it.
    func startAnalysis(of url: URL, regenerating: Bool) {
        guard !isAnalyzing else {
            lastError = "Wait for the analysis to finish."
            return
        }
        isAnalyzing = true
        isVerifyingCalls = verifiesCallsWithCompiler
        analysisProgress = ""
        statusCaption = "Analyzing project…"
        analysisRegenerates = regenerating
        Task {
            do {
                let offer = try await session.analyzeSwiftFolder(at: url)
                analysisOffer = offer
                mapSelection = regenerating ? session.mapSelection
                    : session.rememberedSelection(forProjectAt: offer.sourceDirectory ?? "")
                isAnalyzing = false
                isVerifyingCalls = false
                activeSheet = .mapSelection(regenerating: regenerating)
            } catch {
                lastError = error.localizedDescription
                statusCaption = regenerating ? "Map regeneration failed." : "Map generation failed."
            }
            isAnalyzing = false
            isVerifyingCalls = false
        }
    }

    /// Third step, from the "Choose What to Map" sheet: builds the map of `mapSelection` and opens it.
    func adoptAnalysis(selection: DomainMapSelection) {
        guard let offer = analysisOffer else { return }
        let start = Date()
        do {
            let asNewMap = !analysisRegenerates
            let snapshot = try session.adoptAnalysis(offer, selection: selection, asNewMap: asNewMap)
            showAllNodes = false
            lastLoadMs = Date().timeIntervalSince(start) * 1000
            apply(snapshot, resetSelection: asNewMap)
            if asNewMap { hasOpenedProject = true }
            if let path = offer.sourceDirectory { recents.record(URL(fileURLWithPath: path, isDirectory: true)) }
            recentURLs = recents.urls
            statusCaption = "Mapped \(snapshot.nodes.count) nodes and \(snapshot.edges.count) links from \(offer.title)"
        } catch {
            lastError = error.localizedDescription
        }
    }

    func skipCompilerStep() {
        guard isVerifyingCalls else { return }
        session.skipCompilerStep()
        statusCaption = "Skipping the compiler step…"
    }

    var isConfirmingRegeneration = false

    /// ⌘R: maps the open map's source folder again. Manual changes are replaced, after the user agrees.
    func regenerateFromSources() {
        guard hasOpenedProject else {
            lastError = "Open a generated map first."
            return
        }
        guard !isAnalyzing else {
            lastError = "Wait for the analysis to finish."
            return
        }
        if session.sourceDirectory != nil {
            isConfirmingRegeneration = true
        } else {
            requestImport(.regenerateFolder)
        }
    }

    func confirmRegeneration() {
        isConfirmingRegeneration = false
        guard let path = session.sourceDirectory else { return }
        startAnalysis(of: URL(fileURLWithPath: path, isDirectory: true), regenerating: true)
    }

    /// A Swift file under the map's source folder changed: the map is analyzed again in place. Never under an
    /// analysis or a sheet, whose map must not change under it; then it waits for them.
    func sourcesChanged() {
        guard !isAnalyzing, !isRefreshing else {
            refreshPending = true
            return
        }
        guard activeSheet == nil else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.sourcesChanged() }
            return
        }
        isRefreshing = true
        Task {
            defer { isRefreshing = false }
            do {
                let parsed = try await session.refreshFromSources()
                apply(session.makeSnapshot(), resetSelection: false)
                statusCaption = "Sources changed: \(parsed) file\(parsed == 1 ? "" : "s") analyzed again"
            } catch {
                statusCaption = "Sources changed but cannot be analyzed; showing the last good map"
            }
            if refreshPending {
                refreshPending = false
                sourcesChanged()
            }
        }
    }

    /// The Flow mode's simulator over the flow as it stands; made afresh each time the simulator opens.
    private(set) var flowSimulator: DomainFlowSimulator?

    func openFlowSimulator() {
        guard hasOpenedProject else {
            lastError = "Open a map to simulate its flow."
            return
        }
        flowSimulator = session.makeFlowSimulator()
        activeSheet = .flowSimulator
    }

    func removeConnection(_ connection: DomainConnectionSummary) throws {
        apply(try session.removeConnection(connection), resetSelection: false)
    }

    func updateConnection(_ connection: DomainConnectionSummary, from: String, to: String, label: String) throws {
        apply(try session.updateConnection(connection, from: from, to: to, label: label), resetSelection: false)
    }

    /// Lists the selected node's connections for the editor (`editing`) or for deletion.
    func requestConnectionList(editing: Bool) {
        guard hasOpenedProject, selectedNodeID != nil else {
            lastError = editing ? "Select a node to edit one of its connections." : "Select a node to delete one of its connections."
            return
        }
        guard !connectionsOfSelectedNode.isEmpty else {
            lastError = editing ? "The selected node has no editable connections." : "The selected node has no connections."
            return
        }
        activeSheet = .connectionList(editing: editing)
    }

    func requestAddConnection() {
        guard hasOpenedProject, !nodes.isEmpty else {
            lastError = "Add a node before creating a connection."
            return
        }
        activeSheet = .addConnection
    }

    /// Counts requests to open the inspector's node editor; the inspector expands it when the count changes.
    private(set) var nodeEditorRequest = 0

    func requestNodeEditor() {
        guard hasOpenedProject, selectedNodeID != nil else {
            lastError = "Select a node to edit."
            return
        }
        showInspector = true
        nodeEditorRequest &+= 1
    }

    private(set) var isConfirmingDeletion = false
    private var nodePendingDeletion: (id: String, title: String)?

    func requestDeleteSelectedNode() {
        guard hasOpenedProject, let node = selectedNode else {
            lastError = "Select a node to delete."
            return
        }
        nodePendingDeletion = (node.id, node.title)
        isConfirmingDeletion = true
    }

    func cancelDeletion() {
        isConfirmingDeletion = false
        nodePendingDeletion = nil
    }

    func confirmDeleteSelectedNode() {
        isConfirmingDeletion = false
        if let pending = nodePendingDeletion { deleteNode(id: pending.id) }
        nodePendingDeletion = nil
    }

    var nodePendingDeletionTitle: String? { nodePendingDeletion?.title }

    enum ReplacementDecision: Sendable {
        case save, discard, cancel
    }

    /// An edited map is replaced only after the user saves it or gives the changes up.
    private(set) var isConfirmingReplacement = false
    private var pendingReplacement: (() -> Void)?

    /// Runs `action` now, or once the user has dealt with the unsaved changes of the open map.
    func performAfterConfirmingEdits(_ action: @escaping () -> Void) {
        guard !isAnalyzing else {
            lastError = "Wait for the analysis to finish."
            return
        }
        guard hasOpenedProject, isEdited else {
            action()
            return
        }
        pendingReplacement = action
        isConfirmingReplacement = true
    }

    func resolveReplacement(_ decision: ReplacementDecision) {
        switch decision {
        case .save:
            if saveMap() { runPendingReplacement() }
        case .discard:
            runPendingReplacement()
        case .cancel:
            isConfirmingReplacement = false
            pendingReplacement = nil
        }
    }

    private func runPendingReplacement() {
        isConfirmingReplacement = false
        let replacement = pendingReplacement
        pendingReplacement = nil
        replacement?()
    }

    func incomingEdges(for id: String) -> [DomainEdgeSummary] {
        inspectorEdges(for: id, direction: .callers)
    }

    func outgoingEdges(for id: String) -> [DomainEdgeSummary] {
        inspectorEdges(for: id, direction: .callees)
    }

    private func inspectorEdges(for id: String, direction: CallMapDirection) -> [DomainEdgeSummary] {
        if mode == .tree {
            return referenceExplorer.branches(from: [id], direction: direction).map { branch in
                direction == .callers ? DomainEdgeSummary(from: branch.node.id, to: id, label: "calls")
                    : DomainEdgeSummary(from: id, to: branch.node.id, label: "calls")
            }
        }
        if mode == .memory {
            return referenceExplorer.references(toOrFrom: id, direction: direction).map {
                DomainEdgeSummary(from: $0.from, to: $0.to, label: $0.label)
            }
        }
        return edges.filter { direction == .callers ? $0.to == id : $0.from == id }
    }

    func nodeTitle(for id: String) -> String {
        nodes.first { $0.id == id }?.title ?? referenceExplorer.node(id)?.title ?? id
    }

    func requestImport(_ kind: FileImportKind) {
        performAfterConfirmingEdits {
            self.activeImportKind = kind
            self.isImportingFile = true
        }
    }

    func handleImportedURL(_ url: URL) {
        if activeImportKind == .regenerateFolder {
            startAnalysis(of: url, regenerating: true)
            return
        }
        let start = Date()
        do {
            let snapshot: DomainProjectSnapshot
            switch activeImportKind {
            case .swiftFolder:
                // Mapped in three steps: analysis, choice of what to keep, map (see ``startAnalysis``).
                startAnalysis(of: url, regenerating: false)
                return
            case .markdownFolder:
                snapshot = try session.loadMarkdownFolder(at: url)
                showAllNodes = true
            case .jsonMap:
                snapshot = try session.openJSONMap(at: url)
                showAllNodes = false
            case .regenerateFolder:
                return
            }
            recents.record(url)
            recentURLs = recents.urls
            lastLoadMs = Date().timeIntervalSince(start) * 1000
            apply(snapshot, resetSelection: true)
            hasOpenedProject = true
        } catch {
            lastError = error.localizedDescription
        }
    }

    func openRecent(_ url: URL) {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else {
            lastError = "File or folder no longer exists: \(url.lastPathComponent)"
            return
        }
        performAfterConfirmingEdits {
            self.activeImportKind = isDir.boolValue ? .swiftFolder : .jsonMap
            self.handleImportedURL(url)
        }
    }

    func removeRecent(_ url: URL) {
        recents.remove(url)
        recentURLs = recents.urls
    }

    func newEmptyMap() {
        performAfterConfirmingEdits {
            let start = Date()
            let snapshot = self.session.newEmptyMap()
            self.showAllNodes = true
            self.lastLoadMs = Date().timeIntervalSince(start) * 1000
            self.apply(snapshot, resetSelection: true)
            self.hasOpenedProject = true
        }
    }

    func loadBuiltInSample() {
        performAfterConfirmingEdits {
            let start = Date()
            do {
                let snapshot = try self.session.loadBuiltInSample()
                self.showAllNodes = true
                self.lastLoadMs = Date().timeIntervalSince(start) * 1000
                self.apply(snapshot, resetSelection: true)
                self.hasOpenedProject = true
            } catch {
                self.lastError = error.localizedDescription
            }
        }
    }

    func closeMap() {
        performAfterConfirmingEdits { self.hasOpenedProject = false }
    }

    func toggleShowAllNodes() {
        showAllNodes.toggle()
        let snapshot = session.setShowAllNodes(showAllNodes)
        apply(snapshot, resetSelection: false)
    }

    func addNode(title: String, module: String, documentation: String, colorHex: String? = nil) {
        do {
            let result = try session.addNode(title: title, module: module, documentation: documentation, colorHex: colorHex)
            apply(result.snapshot, resetSelection: false)
            selectedNodeID = result.id
        } catch {
            lastError = error.localizedDescription
        }
    }

    func updateNode(id: String, title: String, module: String, documentation: String) {
        do {
            let snapshot = try session.updateNode(id: id, title: title, module: module, documentation: documentation)
            apply(snapshot, resetSelection: false)
        } catch {
            lastError = error.localizedDescription
        }
    }

    func updateNodeAppearance(id: String, colorHex: String? = nil, symbolName: String? = nil) {
        do {
            let snapshot = try session.updateAppearance(id: id, colorHex: colorHex, symbolName: symbolName)
            apply(snapshot, resetSelection: false)
        } catch {
            lastError = error.localizedDescription
        }
    }

    func toggleHiddenType(_ typeID: String) {
        if options.hiddenTypes.contains(typeID) {
            options.hiddenTypes.remove(typeID)
        } else {
            options.hiddenTypes.insert(typeID)
        }
    }

    func toggleHiddenLinkType(_ typeID: String) {
        options.hiddenLinkTypes.formSymmetricDifference([typeID])
    }

    func toggleHiddenModule(_ moduleName: String) {
        if options.hiddenModules.contains(moduleName) {
            options.hiddenModules.remove(moduleName)
        } else {
            options.hiddenModules.insert(moduleName)
        }
    }

    /// Lays the nodes out again from where they are, and shows them on their way. Saved places are left as they are in
    /// the map.
    func animateLayout() {
        var start: [String: CGPoint]?
        if mode == .groups {
            start = groupPositions
            groupPositions = OverviewForceLayout.positions(nodes: nodes, edges: edges, separateGroups: true,
                                                           previous: groupPositions, forces: options.forces, movesAll: true)
        } else if mode != .local {
            let places = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, CGPoint(x: $0.x, y: $0.y)) })
            let next = OverviewForceLayout.positions(nodes: nodes, edges: edges, previous: places, forces: options.forces, movesAll: true)
            var moved = nodes
            for index in moved.indices {
                guard let place = next[moved[index].id] else { continue }
                (moved[index].x, moved[index].y) = (place.x, place.y)
            }
            start = places
            nodes = moved
        }
        layoutRun = LayoutRun(revision: (layoutRun?.revision ?? 0) + 1, start: start, movesAll: true)
        fitCanvas()
    }

    /// Hands the layout about to be shown to the canvas that shows it, once.
    func takeLayoutRun() -> LayoutRun? {
        guard let run = layoutRun, run.revision != shownLayoutRun else { return nil }
        shownLayoutRun = run.revision
        return run
    }

    /// Takes the places where the nodes came to rest on the canvas. Saved ones stay.
    func adoptLayout(_ places: [String: CGPoint], groups: Bool) {
        if groups {
            let merged = groupPositions.merging(places) { _, new in new }
            if merged != groupPositions { groupPositions = merged }
            return
        }
        var moved = nodes
        for index in moved.indices where !moved[index].hasSavedPosition {
            guard let place = places[moved[index].id] else { continue }
            moved[index].x = place.x
            moved[index].y = place.y
        }
        if moved != nodes { nodes = moved }
    }

    /// Zooms the graph by `factor` around `point` of a canvas whose graph is centered at `center`, within `range`.
    func zoomCanvas(by factor: Double, around point: CGPoint, center: CGPoint, range: ClosedRange<Double>) {
        let next = min(max(zoom * factor, range.lowerBound), range.upperBound)
        let ratio = next / zoom
        guard ratio != 1 else { return }
        panX = point.x - center.x - (point.x - center.x - panX) * ratio
        panY = point.y - center.y - (point.y - center.y - panY) * ratio
        zoom = next
    }

    /// How far the diagrams of the Memory and Tree modes zoom.
    static let diagramZoomRange = 0.25...3.0

    func fitCanvas() {
        zoom = 1
        panX = 0
        panY = 0
        fitRevision += 1
    }

    func resetLayout() {
        let snapshot = session.makeSnapshot()
        apply(snapshot, resetSelection: false, rebuildLayout: true)
    }

    func centerOn(worldX: Double, worldY: Double, canvasSize: CGSize) {
        panX = Double(canvasSize.width) / 2 - worldX * zoom
        panY = Double(canvasSize.height) / 2 - worldY * zoom
    }

    func moveNode(id: String, to x: Double, y: Double) {
        do {
            let snapshot = try session.moveNode(id: id, x: x, y: y)
            apply(snapshot, resetSelection: false)
        } catch {
            lastError = error.localizedDescription
        }
    }

    func moveGroupNode(id: String, to point: CGPoint) {
        groupPositions[id] = point
    }

    func connect(from sourceID: String, to targetID: String, label: String = "calls") {
        do {
            let snapshot = try session.connect(from: sourceID, to: targetID, label: label)
            apply(snapshot, resetSelection: false)
        } catch {
            lastError = error.localizedDescription
        }
    }

    func deleteNode(id: String) {
        do {
            let snapshot = try session.deleteNode(id: id)
            if selectedNodeID == id { selectedNodeID = nil }
            apply(snapshot, resetSelection: false)
        } catch {
            lastError = error.localizedDescription
        }
    }

    func resetViewport() {
        zoom = 1.0
        panX = 0
        panY = 0
        cameraYaw = 0.45
        cameraPitch = 0.25
    }

    func runSimulation(screen: FlowScreen, trigger: FlowTrigger) {
        var log: [String] = ["▶ \(screen.name) · \(trigger.title) (\(trigger.eventName))"]
        for (i, step) in trigger.steps.enumerated() where step.isEnabled {
            log.append("  \(i + 1). [\(step.title)] \(step.detail)")
        }
        log.append("✓ Completed (\(trigger.steps.filter(\.isEnabled).count) steps)")
        simulationLog = log
    }

    func addFlowStep(screenID: UUID, triggerID: UUID, title: String, detail: String) {
        guard let sIdx = flowScreens.firstIndex(where: { $0.id == screenID }),
              let tIdx = flowScreens[sIdx].triggers.firstIndex(where: { $0.id == triggerID }) else { return }
        flowScreens[sIdx].triggers[tIdx].steps.append(FlowActionStep(title: title, detail: detail))
    }

    private func apply(_ snapshot: DomainProjectSnapshot, resetSelection: Bool, rebuildLayout: Bool = false) {
        let topologyChanged = resetSelection || rebuildLayout || nodes.map(\.id) != snapshot.nodes.map(\.id) || edges != snapshot.edges
        let previous = resetSelection || rebuildLayout ? [:] : Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, CGPoint(x: $0.x, y: $0.y)) })
        documentRevision &+= 1
        projectName = snapshot.projectName
        fileURL = snapshot.fileURL
        isEdited = snapshot.isEdited
        let settled = topologyChanged
            ? OverviewForceLayout.positions(nodes: snapshot.nodes, edges: snapshot.edges, previous: previous,
                                            forces: options.forces)
            : previous
        if topologyChanged {
            layoutRun = LayoutRun(revision: (layoutRun?.revision ?? 0) + 1, start: previous)
        }
        nodes = snapshot.nodes.map { node in
            guard !node.hasSavedPosition, let position = settled[node.id] else { return node }
            var placed = node
            placed.x = position.x
            placed.y = position.y
            return placed
        }
        edges = snapshot.edges
        modules = snapshot.modules
        typeCounts = snapshot.typeCounts
        linkTypeCounts = snapshot.linkTypeCounts
        stats = snapshot.stats
        if topologyChanged {
            groupPositions = [:]
            if mode == .groups { prepareGroups() }
        }
        if resetSelection {
            history = session.historyTimeline()
            historyProgress = 1
            groupQuery = ""
            restorePlannedFlow()
            deselectFlow()
            flowDetailsTab = .info
            flowHiddenEvents = nil
            treeRootID = nil
            treeSelection = nil
            treeShowsCalls = false
            pathStartID = nil
            searchQuery = ""
            moduleFilter = nil
            zoom = 1.0
            panX = 0
            panY = 0
            selectedNodeID = mode == .local || mode == .memory ? snapshot.nodes.first?.id : nil
        } else if let current = selectedNodeID, !snapshot.nodes.contains(where: { $0.id == current }) {
            if referenceExplorer.node(current) == nil {
                selectedNodeID = snapshot.nodes.first?.id
            }
        }
    }

    private func seedDefaultFlowScreens() {
        flowScreens = [
            FlowScreen(
                name: "WelcomeScreen",
                isStartScreen: true,
                triggers: [
                    FlowTrigger(
                        title: "Map Swift Code…",
                        eventName: "Button",
                        steps: [
                            FlowActionStep(title: "FileImporter", detail: "Select Swift folder"),
                            FlowActionStep(title: "Call Function", detail: "SwiftCodeGraphSource.load()"),
                            FlowActionStep(title: "Navigate", detail: "Open WorkspaceShellView"),
                        ]
                    ),
                ]
            ),
            FlowScreen(
                name: "WorkspaceShellView",
                triggers: [
                    FlowTrigger(
                        title: "Command Palette (⌘K)",
                        eventName: "shortcut",
                        steps: [
                            FlowActionStep(title: "Set State", detail: "showCommandPalette = true"),
                        ]
                    ),
                    FlowTrigger(
                        title: "Render Stats HUD (⌥⌘D)",
                        eventName: "shortcut",
                        steps: [
                            FlowActionStep(title: "Toggle State", detail: "showStatsHUD.toggle()"),
                        ]
                    ),
                ]
            ),
        ]
    }
}
