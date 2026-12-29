import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

    @MainActor
struct WorkspaceView: View {
    @Bindable var store: StudioWorkspaceStore
    @State private var collapsedTriggerCategories: Set<TriggerCategory> = []
    @State private var expandedModules: Set<String> = []
    @State private var modulesExpanded = true
    @FocusState private var searchFocused: Bool

    private var hasDedicatedStageControls: Bool { store.mode != .memory && store.mode != .tree }
    private var usesReferenceSidebar: Bool { store.mode != .tree || store.showsSourceTree }

    private var columnVisibility: Binding<NavigationSplitViewVisibility> {
        Binding(
            get: { store.showNavigation ? .all : .detailOnly },
            set: { store.showNavigation = $0 != .detailOnly }
        )
    }

    var body: some View {
        NavigationSplitView(columnVisibility: columnVisibility) {
            if store.mode == .flow { FlowWorkspaceLibrary(store: store) }
            else { sidebar }
        } detail: {
            VStack(spacing: 0) {
                modeStrip
                if !hasDedicatedStageControls { topModeBar }
                Divider()
                HStack(spacing: 0) {
                    ZStack(alignment: .topTrailing) {
                        mainStage
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        if store.showStatsHUD {
                            statsHUD
                                .padding(14)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    if store.showInspector {
                        Divider()
                        InspectorView(store: store)
                            .frame(width: 290)
                            .frame(maxHeight: .infinity)
                            .background(store.isDarkMode ? Color(red: 0.13, green: 0.13, blue: 0.14) : Color(red: 0.96, green: 0.96, blue: 0.97))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                if !hasDedicatedStageControls {
                    Divider()
                    bottomStatusBar
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button {
                    store.closeMap()
                } label: {
                    Label("Welcome", systemImage: "chevron.left")
                        .fixedSize()
                }
                .help("Close the map and go back to Welcome")
            }
            ToolbarItem(placement: .principal) {
                HStack(spacing: 8) {
                    Text(store.documentTitle)
                        .font(.headline)
                        .lineLimit(1)
                    if store.isEdited {
                        Text("Edited")
                            .font(.caption)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.22))
                            .clipShape(Capsule())
                    }
                }
            }
            ToolbarItem(placement: .primaryAction) {
                HStack(spacing: 6) {
                    documentMenu
                    Button {
                        store.activeSheet = .addNode
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add Node")
                    Button {
                        store.activeSheet = .commandPalette
                    } label: {
                        Image(systemName: "command")
                    }
                    .accessibilityLabel("Commands")
                    .keyboardShortcut("k", modifiers: .command)
                    Button {
                        store.showOptionsPopover.toggle()
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                    .accessibilityLabel("Graph Filters and Settings")
                    .popover(isPresented: $store.showOptionsPopover) {
                        GraphOptionsView(store: store)
                    }
                    Button {
                        store.showStatsHUD.toggle()
                    } label: {
                        Image(systemName: "gauge.with.dots.needle.67percent")
                    }
                    Menu {
                        ForEach(StudioAppearance.allCases) { appearance in
                            Button(appearance.title) {
                                store.appearance = appearance
                            }
                        }
                    } label: {
                        Image(systemName: store.isDarkMode ? "moon" : "sun.max")
                    }
                    .accessibilityLabel("Appearance")
                    Button {
                        store.showInspector.toggle()
                    } label: {
                        Image(systemName: "sidebar.right")
                    }
                    .accessibilityLabel(store.showInspector ? "Hide Details" : "Show Details")
                }
            }
        }
        .sheet(isPresented: Binding(
            get: { store.activeSheet != nil },
            set: { if !$0 { store.activeSheet = nil } }
        )) {
            switch store.activeSheet {
            case .commandPalette: CommandPaletteView(store: store)
            case .addNode: AddNodeSheet(store: store)
            default: MapEditorSheets(store: store)
            }
        }
        .onChange(of: store.isSearchFocused) { _, requested in
            guard requested else { return }
            searchFocused = true
            store.isSearchFocused = false
        }
    }

    private var modeStrip: some View {
        let selectedInk = store.isDarkMode ? Color.white : Color.black
        // No scroll view here: AppKit's, which SwiftUI uses, took the clicks on the buttons.
        return HStack(spacing: 4) {
                ForEach(StudioMode.allCases) { mode in
                    Button {
                        store.mode = mode
                    } label: {
                        Label(mode.rawValue, systemImage: mode.symbolName)
                            .font(.system(size: 11, weight: store.mode == mode ? .semibold : .medium))
                            .foregroundStyle(store.mode == mode ? selectedInk : Color.gray)
                            .fixedSize()
                            .padding(.horizontal, 7)
                            .padding(.vertical, 6)
                            .background(store.mode == mode ? store.studioPanelColor : Color.gray.opacity(0.09))
                            .cornerRadius(6)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(store.mode == mode ? .isSelected : [])
                }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity)
        .background(store.studioCanvasColor)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(usesReferenceSidebar ? "Explorer" : store.projectName)
                    .font(.headline)
                    .lineLimit(1)
                Text("\(store.stats.totalNodes) nodes · \(store.stats.totalEdges) edges")
                    .font(.caption)
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.top, 10)

            explorerSearch

            if usesReferenceSidebar {
                modulePanel
            } else if !store.modules.isEmpty {
                Picker("Module", selection: $store.moduleFilter) {
                    Text("All Modules (\(store.modules.count))").tag(Optional<String>.none)
                    ForEach(store.modules, id: \.self) { module in
                        Text(module).tag(Optional(module))
                    }
                }
                .labelsHidden()
                .padding(.horizontal, 12)
            }

            if store.showsSourceTree {
                triggerSidebar
            } else if usesReferenceSidebar {
                memorySidebar
            } else {
                nodeSidebar
            }
        }
        .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 320)
    }

    private var explorerSearch: some View {
        let dark = store.isDarkMode
        let background = Color(white: dark ? 1 : 0, opacity: dark ? 0.065 : 0.055)
        let border = Color(white: dark ? 1 : 0, opacity: dark ? 0.16 : 0.08)
        return TextField(store.showsSourceTree ? "Search triggers…" : "Search nodes…", text: $store.searchQuery)
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .focused($searchFocused)
            .padding(.horizontal, 10)
            .frame(height: 20)
            .background(RoundedRectangle(cornerRadius: 5).fill(background))
            .overlay {
                RoundedRectangle(cornerRadius: 5)
                    .stroke(searchFocused ? Color.accentColor : border, lineWidth: 1)
                    .padding(0.5)
                    .allowsHitTesting(false)
            }
            .padding(.horizontal, 12)
    }

    private var documentMenu: some View {
        Menu {
            Button("Map Swift Code…") { store.requestImport(.swiftFolder) }
            Button("Import Markdown Notes…") { store.requestImport(.markdownFolder) }
            Button("Open Existing Map…") { store.requestImport(.jsonMap) }
            Divider()
            Button("Save") { store.saveMap() }
                .disabled(!store.hasOpenedProject)
            Button("Save As…") { store.activeSheet = .save }
                .disabled(!store.hasOpenedProject)
            Button("Export Graph as JSON…") { store.activeSheet = .exportGraph }
                .disabled(!store.hasOpenedProject)
            Divider()
            Button("Architecture Demo") { store.loadBuiltInSample() }
            Button("New Empty Map") { store.newEmptyMap() }
        } label: {
            Image(systemName: "tray.and.arrow.down")
        }
        .accessibilityLabel("Project files")
        .fixedSize()
    }

    private var modulePanel: some View {
        let modules = store.referenceExplorer.modulesBySize.sorted { $0.name < $1.name }
        return VStack(alignment: .leading, spacing: 7) {
            Button {
                modulesExpanded.toggle()
            } label: {
                HStack {
                    Text("Modules").font(.headline)
                    Spacer(minLength: 0)
                    Image(systemName: modulesExpanded ? "chevron.down" : "chevron.right")
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            if modulesExpanded {
                HStack(spacing: 12) {
                    Button("Show All") { store.options.hiddenModules.removeAll(); store.moduleFilter = nil }
                    Button("Hide All") { store.options.hiddenModules = Set(modules.map(\.name)); store.moduleFilter = nil }
                }
                .buttonStyle(.plain)
                .font(.caption)
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 5)], alignment: .leading, spacing: 5) {
                        ForEach(modules, id: \.name) { module in
                            let color = store.moduleColor(module.name)
                            let hidden = store.options.hiddenModules.contains(module.name)
                            Button {
                                store.moduleFilter = nil
                                store.toggleHiddenModule(module.name)
                            } label: {
                                HStack(spacing: 4) {
                                    Circle().fill(color).frame(width: 7, height: 7)
                                    Text(module.name).lineLimit(1)
                                    Text(String(module.count)).foregroundStyle(.secondary)
                                }
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(color.opacity(0.16))
                                .cornerRadius(12)
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.6), lineWidth: 1))
                                .opacity(hidden ? 0.4 : 1)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(module.name), \(module.count) nodes, \(hidden ? "hidden" : "visible")")
                        }
                    }
                    .padding(1)
                    .padding(.trailing, 10)
                }
                .frame(height: min(174, Double((modules.count + 1) / 2) * 25))
            }
        }
        .padding(12)
        .background(store.studioPanelColor)
        .cornerRadius(8)
        .padding(.horizontal, 6)
    }

    private var memorySidebar: some View {
        let query = ExplorerSearchQuery(store.searchQuery)
        let searching = !store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let nodes = store.referenceExplorer.navigatorNodes.filter { node in
            !store.options.hiddenModules.contains(node.moduleName) && !store.options.hiddenTypes.contains(node.typeID)
                && (!searching || query.matches(node.title) || query.matches(node.moduleName) || query.matches(node.filePath))
        }
        let byModule = Dictionary(grouping: nodes, by: \.moduleName)
        let activeModule = store.selectedNode?.moduleName
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 5) {
                Text("Nodes").font(.headline).padding(.bottom, 4)
                ForEach(byModule.keys.sorted(), id: \.self) { module in
                    let members = byModule[module, default: []]
                    let open = searching || expandedModules.contains(module)
                    Button {
                        if open { expandedModules.remove(module) }
                        else { expandedModules.insert(module) }
                    } label: {
                        Label("\(module) (\(members.count))", systemImage: open ? "chevron.down" : "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                    if open {
                        ForEach(members) { node in
                            Button {
                                store.selectedNodeID = node.id
                            } label: {
                                HStack(spacing: 7) {
                                    Image(systemName: node.symbolName).foregroundStyle(store.moduleColor(module))
                                        .frame(width: 16)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(node.title).font(.subheadline).lineLimit(1)
                                        Text(node.typeName).font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(5)
                                .background(store.selectedNodeID == node.id ? Color.green.opacity(0.15) : Color.clear)
                                .cornerRadius(6)
                            }
                            .buttonStyle(.plain)
                            .padding(.leading, 9)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
        }
        .background(store.studioPanelColor)
        .cornerRadius(8)
        .padding(.horizontal, 6)
        .onAppear { if let activeModule { expandedModules.insert(activeModule) } }
        .onChange(of: activeModule) { _, name in if let name { expandedModules.insert(name) } }
    }

    private var nodeSidebar: some View {
        List(selection: $store.selectedNodeID) {
                ForEach(store.filteredNodes) { node in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(node.color.uiColor)
                            .frame(width: 8, height: 8)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(node.title)
                                .font(.body)
                                .lineLimit(1)
                            Text("\(node.typeName) · \(node.moduleName)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                    }
                    .tag(node.id)
                    .contextMenu {
                        Button("Open in Xcode") {
                            store.selectedNodeID = node.id
                            store.openSelectedNodeInXcode()
                        }
                        .disabled(node.filePath.isEmpty)
                        if store.pathStartID == nil {
                            Button("Find Path From Selection") {
                                store.selectedNodeID = node.id
                                store.startPathFromSelection()
                            }
                        } else {
                            Button("Clear Path") { store.clearPath() }
                        }
                        Divider()
                        Button("Delete", role: .destructive) {
                            store.selectedNodeID = node.id
                            store.requestDeleteSelectedNode()
                        }
                    }
                }
        }
        .listStyle(.sidebar)
    }

    private var triggerSidebar: some View {
        let hidden = store.options.hiddenModules
        let sections = store.sourceFlowTree.triggerSections(query: store.searchQuery, hiddenModules: hidden,
                                                            collapsed: collapsedTriggerCategories)
        return ScrollView {
            VStack(alignment: .leading, spacing: 7) {
                Text("Triggers").font(.headline).padding(.bottom, 4)
                ForEach(sections, id: \.category) { section in
                    Button {
                        if section.isCollapsed { collapsedTriggerCategories.remove(section.category) }
                        else { collapsedTriggerCategories.insert(section.category) }
                    } label: {
                        Label("\(section.category.title) (\(section.count))",
                              systemImage: section.isCollapsed ? "chevron.right" : "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                    ForEach(section.triggers) { trigger in
                        Button {
                            store.selectTreeRoot(trigger.id)
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "bolt.fill").foregroundStyle(.orange)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(trigger.title).font(.subheadline).lineLimit(1)
                                    Text("\(trigger.module ?? "") · \(trigger.conditions) conditions · \(trigger.actions) actions")
                                        .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(5)
                            .background(store.treeRootID == trigger.id ? Color.green.opacity(0.15) : Color.clear)
                            .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                        .padding(.leading, 9)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
        }
        .background(store.studioPanelColor)
        .cornerRadius(8)
        .padding(.horizontal, 6)
    }

    private var topModeBar: some View {
        HStack(spacing: 10) {
            Label(store.mode.rawValue, systemImage: store.mode.symbolName)
                .font(.headline)
            if !store.stats.caption.isEmpty {
                Text(store.stats.caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Toggle("All Declarations", isOn: Binding(
                get: { store.showAllNodes },
                set: { _ in store.toggleShowAllNodes() }
            ))
            .toggleStyle(.checkbox)
            .controlSize(.small)

            Button("Reset View") {
                store.resetViewport()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var mainStage: some View {
        switch store.mode {
        case .flow: FlowCanvasView(store: store)
        case .memory: MemoryGraphCanvasView(store: store)
        case .tree:
            if store.showsSourceTree { SourceFlowTreeView(store: store) }
            else { CallMapTreeView(store: store) }
        default: GraphCanvasView(store: store)
        }
    }

    private var statsHUD: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Render & Domain Stats", systemImage: "gauge.with.dots.needle.67percent")
                    .font(.caption)
                    .fontWeight(.semibold)
                Spacer()
                Button {
                    store.showStatsHUD = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2)
                }
                .buttonStyle(.borderless)
            }
            Divider()
            statRow("Backend", store.backendName)
            statRow("Project", store.projectName)
            statRow("Visible Nodes", "\(store.visibleNodes.count) / \(store.stats.totalNodes)")
            statRow("Visible Edges", "\(store.visibleEdges.count) / \(store.stats.totalEdges)")
            statRow("Declarations", "\(store.stats.declarations)")
            statRow("Call Links", "\(store.stats.callLinks) (\(store.stats.ambiguousCallLinks) amb.)")
            statRow("Modules", "\(store.stats.moduleCount)")
            statRow("Last Load", String(format: "%.1f ms", store.lastLoadMs))
            ZoomStat(store: store)
            Divider()
            PerformancePanel(store: store)
        }
        .padding(12)
        .frame(width: 230)
        .background(store.isDarkMode ? Color(red: 0.12, green: 0.13, blue: 0.16).opacity(0.94) : Color.white.opacity(0.94))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.blue.opacity(0.35), lineWidth: 1)
        )
    }

    private func statRow(_ label: String, _ value: String) -> some View { StatRow(label: label, value: value) }

    private func zoom(by factor: Double) {
        store.zoomCanvas(by: factor, around: .zero, center: .zero, range: StudioWorkspaceStore.diagramZoomRange)
    }

    private var bottomStatusBar: some View {
        HStack(spacing: 12) {
            Text("Backend: \(store.backendName)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Divider().frame(height: 12)
            Text("Visible: \(store.visibleNodes.count) nodes, \(store.visibleEdges.count) edges")
                .font(.caption)
                .foregroundStyle(.secondary)
            if store.lastLoadMs > 0 {
                Divider().frame(height: 12)
                Text(String(format: "Loaded in %.1f ms", store.lastLoadMs))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !store.statusCaption.isEmpty {
                Text(store.statusCaption).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            HStack(spacing: 6) {
                Button("-") {
                    zoom(by: 1 / 1.1)
                }
                .controlSize(.small)
                Text("\(Int(store.zoom * 100))%")
                    .font(.caption)
                    .frame(width: 42)
                Button("+") {
                    zoom(by: 1.1)
                }
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
    }
}

@MainActor
struct AddNodeSheet: View {
    @Bindable var store: StudioWorkspaceStore
    @State private var title: String = ""
    @State private var moduleName: String = "App"
    @State private var documentation: String = ""
    @State private var selectedColorHex: String = NodeAppearance.presetColors[4].hex

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Add Graph Node")
                .font(.title3)
                .fontWeight(.semibold)

            VStack(alignment: .leading, spacing: 6) {
                Text("Title").font(.caption).foregroundStyle(.secondary)
                TextField("e.g. DetailView", text: $title)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Module / Group").font(.caption).foregroundStyle(.secondary)
                TextField("e.g. UI, Domain, Network", text: $moduleName)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Color").font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    ForEach(NodeAppearance.presetColors, id: \.hex) { preset in
                        let c = NodeAppearance.rgb(from: preset.hex)?.uiColor ?? .blue
                        Button {
                            selectedColorHex = preset.hex
                        } label: {
                            Circle()
                                .fill(c)
                                .frame(width: 20, height: 20)
                                .overlay(
                                    Circle()
                                        .stroke(selectedColorHex == preset.hex ? Color.white : Color.clear, lineWidth: 2)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Documentation").font(.caption).foregroundStyle(.secondary)
                TextEditor(text: $documentation)
                    .frame(height: 68)
            }

            HStack {
                Spacer()
                Button("Cancel") {
                    store.activeSheet = nil
                }
                Button("Create") {
                    store.addNode(title: title, module: moduleName, documentation: documentation, colorHex: selectedColorHex)
                    store.activeSheet = nil
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.top, 6)
        }
        .padding(20)
        .frame(width: 380)
    }
}

private struct StatRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption2)
                .fontWeight(.medium)
                .lineLimit(1)
        }
    }
}

/// A view of its own: read by the window, the zoom would have the whole window made again at each of its steps.
@MainActor
private struct ZoomStat: View {
    let store: StudioWorkspaceStore
    var body: some View { StatRow(label: "Zoom", value: "\(Int(store.zoom * 100))%") }
}
