import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

@MainActor
struct InspectorView: View {
    @Bindable var store: StudioWorkspaceStore
    @Environment(\.self) private var environment
    @State private var draftTitle: String = ""
    @State private var draftModule: String = ""
    @State private var draftDocs: String = ""
    @State private var loadedNodeID: String? = nil
    @State private var showsNodeEditor: Bool = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if store.mode == .flow {
                    // The Flow mode edits planned screens, triggers and steps, not map nodes.
                    FlowInspectorView(store: store)
                } else if let row = store.inspectedTreeRow {
                    TreeRowDetailsView(store: store, row: row)
                    if row.nodeID != nil, let node = store.selectedNode { nodeInspector(node) }
                } else if let node = store.selectedNode {
                    nodeSummary(node)
                    nodeInspector(node)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Node details").font(.system(size: 12, weight: .semibold))
                        Image(systemName: "point.3.connected.trianglepath.dotted")
                            .font(.title2).foregroundStyle(.secondary)
                        Text("Select a node to explore its documentation and relationships.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(store.studioPanelColor)
                    .cornerRadius(8)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Canvas").font(.system(size: 12, weight: .semibold))
                        HStack {
                            Text("Studio Appearance").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                            Button { store.appearance = .light } label: { Image(systemName: "sun.max") }
                                .accessibilityLabel("Light appearance")
                                .disabled(store.appearance == .light)
                            Button { store.appearance = .dark } label: { Image(systemName: "moon") }
                                .accessibilityLabel("Dark appearance")
                                .disabled(store.appearance == .dark)
                            Button { store.appearance = .automatic } label: { Image(systemName: "circle.lefthalf.filled") }
                                .accessibilityLabel("Follow the system appearance")
                                .disabled(store.appearance == .automatic)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(store.studioPanelColor)
                    .cornerRadius(8)
                }
            }
            .padding(14)
        }
        .onChange(of: store.selectedNodeID) { _, _ in
            syncDrafts()
        }
        .onChange(of: store.nodeEditorRequest) { _, _ in
            showsNodeEditor = true
        }
        .onAppear {
            syncDrafts()
        }
    }

    private func nodeSummary(_ node: DomainNodeSummary) -> some View {
        let trigger = store.showsSourceTree ? store.sourceFlowTree.triggers.first { $0.id == node.id } : nil
        let color = node.colorOverride?.uiColor ?? store.moduleColor(node.moduleName)
        let accent = trigger == nil ? color : Color.orange
        return VStack(alignment: .leading, spacing: 9) {
            Text(trigger == nil ? "Node details" : "Trigger details")
                .font(.system(size: 12, weight: .semibold))
            HStack(spacing: 10) {
                Image(systemName: trigger == nil ? node.symbolName : "bolt.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 39, height: 39)
                    .background(accent.opacity(0.15))
                    .cornerRadius(9)
                VStack(alignment: .leading, spacing: 4) {
                    Text(trigger?.title ?? node.title).font(.headline).lineLimit(2)
                    Text("\(node.moduleName) · \(trigger == nil ? node.typeName : "Trigger")")
                        .font(.caption).foregroundStyle(accent)
                }
            }
            if !node.filePath.isEmpty {
                Text(node.filePath).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            }
            if let trigger {
                Text(trigger.category.title).font(.subheadline)
                Text(trigger.category.summary).font(.caption).foregroundStyle(.secondary)
                summaryCount("Conditions", trigger.conditions)
                summaryCount("Actions", trigger.actions)
            } else {
                summaryCount("Incoming", store.incomingEdges(for: node.id).count)
                summaryCount("Outgoing", store.outgoingEdges(for: node.id).count)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(store.studioPanelColor)
        .cornerRadius(8)
    }

    private func hex(of color: Color) -> String {
        let resolved = color.resolve(in: environment)
        func byte(_ component: Float) -> Int { Int((min(1, max(0, component)) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(resolved.red), byte(resolved.green), byte(resolved.blue))
    }

    private func summaryCount(_ title: String, _ count: Int) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(String(count)).monospacedDigit()
        }
        .font(.caption)
    }

    private func syncDrafts() {
        guard let node = store.selectedNode else {
            loadedNodeID = nil
            return
        }
        if loadedNodeID != node.id {
            loadedNodeID = node.id
            draftTitle = node.title
            draftModule = node.moduleName
            draftDocs = node.documentation
        }
    }

    @ViewBuilder
    /// "Find Path From Selection" starts a lookup from the selected node; the path to the node selected after it
    /// is listed here and drawn on the canvas.
    private func pathSection(_ node: DomainNodeSummary) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Path").font(.system(size: 12, weight: .semibold))
            if let start = store.pathStartID {
                if node.id == start {
                    Text("From \(node.title): select another node.")
                        .font(.caption).foregroundStyle(.secondary)
                } else if let path = store.currentPath {
                    Text("\(path.hops) hop\(path.hops == 1 ? "" : "s")\(path.followsDirection ? "" : ", against the links' direction")")
                        .font(.caption)
                    ForEach(Array(path.nodes.enumerated()), id: \.offset) { index, id in
                        HStack(spacing: 5) {
                            Image(systemName: index == 0 || index == path.nodes.count - 1 ? "circle.fill" : "arrow.right")
                                .font(.system(size: 8))
                                .foregroundStyle(Color.green)
                            Text(store.nodeTitle(for: id)).lineLimit(1)
                        }
                        .font(.caption)
                    }
                } else {
                    Text("No path from \(store.nodeTitle(for: start)) over the map's links.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Button("Clear Path") { store.clearPath() }
                    .controlSize(.small)
            } else {
                Button("Find Path From Selection") { store.startPathFromSelection() }
                    .controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func nodeInspector(_ node: DomainNodeSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Circle()
                    .fill(node.color.uiColor)
                    .frame(width: 10, height: 10)
                Text(node.typeName)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(node.color.uiColor.opacity(0.18))
                    .cornerRadius(999)
                Spacer()
                if let line = node.line {
                    Text("Line \(line)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Picker("Node Type", selection: Binding(
                get: { node.typeID },
                set: { store.setNodeType(node.id, to: $0) }
            )) {
                ForEach(store.nodeTypes) { type in Text(type.name).tag(type.id) }
            }
            Button("Edit Node Type…") { store.activeSheet = .nodeType(node.typeID) }
                .controlSize(.small)

            if store.canAddPort(to: node.id) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(store.ports(for: node.id), id: \.self) { port in
                        Label(port, systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                            .font(.caption)
                    }
                    Button("Add Port…") { store.activeSheet = .addPort(node.id) }
                        .controlSize(.small)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Appearance")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    ForEach(NodeAppearance.presetColors, id: \.hex) { preset in
                        let c = NodeAppearance.rgb(from: preset.hex)?.uiColor ?? .blue
                        Button {
                            store.updateNodeAppearance(id: node.id, colorHex: preset.hex)
                        } label: {
                            Circle()
                                .fill(c)
                                .frame(width: 18, height: 18)
                        }
                        .buttonStyle(.plain)
                    }
                    ColorPicker("Custom color", selection: Binding(
                        get: { node.colorOverride?.uiColor ?? store.moduleColor(node.moduleName) },
                        set: { store.updateNodeAppearance(id: node.id, colorHex: hex(of: $0)) }
                    ), supportsOpacity: false)
                    .labelsHidden()
                }
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(NodeAppearance.presetSymbols.enumerated()), id: \.offset) { _, row in
                        HStack(spacing: 6) {
                            ForEach(row, id: \.self) { sym in
                                Button {
                                    store.updateNodeAppearance(id: node.id, symbolName: sym)
                                } label: {
                                    Image(systemName: sym)
                                        .font(.caption)
                                        .frame(width: 24, height: 22)
                                        .background(node.symbolName == sym ? Color.blue.opacity(0.28) : Color.gray.opacity(0.14))
                                        .cornerRadius(5)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            Divider()

            DisclosureGroup("Edit Node…", isExpanded: $showsNodeEditor) {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Title").font(.caption).foregroundStyle(.secondary)
                        TextField("Title", text: $draftTitle)
                            .textFieldStyle(.roundedBorder)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Module / Group").font(.caption).foregroundStyle(.secondary)
                        TextField("Module", text: $draftModule)
                            .textFieldStyle(.roundedBorder)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Documentation").font(.caption).foregroundStyle(.secondary)
                        TextEditor(text: $draftDocs)
                            .frame(height: 84)
                    }

                    Button("Apply Changes") {
                        store.updateNode(id: node.id, title: draftTitle, module: draftModule, documentation: draftDocs)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                .padding(.top, 6)
            }

            let outgoing = store.outgoingEdges(for: node.id)
            let incoming = store.incomingEdges(for: node.id)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Outgoing (\(outgoing.count))")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Menu("Connect…") {
                        ForEach(store.nodes.filter { $0.id != node.id }.prefix(25)) { candidate in
                            Button(candidate.title) {
                                store.connect(from: node.id, to: candidate.id)
                            }
                        }
                    }
                }
                ForEach(outgoing) { edge in
                    Button {
                        store.selectedNodeID = edge.to
                    } label: {
                        HStack {
                            Text("→ \(store.nodeTitle(for: edge.to))")
                                .font(.caption)
                                .lineLimit(1)
                            Spacer()
                            Text(edge.label)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Incoming (\(incoming.count))")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                ForEach(incoming) { edge in
                    Button {
                        store.selectedNodeID = edge.from
                    } label: {
                        HStack {
                            Text("← \(store.nodeTitle(for: edge.from))")
                                .font(.caption)
                                .lineLimit(1)
                            Spacer()
                            Text(edge.label)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            pathSection(node)

            Divider()

            HStack {
                Button("Open in Xcode") {
                    store.openSelectedNodeInXcode()
                }
                .disabled(node.filePath.isEmpty)
                Spacer()
                Button("Delete Node", role: .destructive) {
                    store.requestDeleteSelectedNode()
                }
                .buttonStyle(.bordered)
            }
        }
    }
}

/// What a row of the Tree is: a condition and its branches, a call and where it leads, or a trigger and what it reaches.
@MainActor
private struct TreeRowDetailsView: View {
    let store: StudioWorkspaceStore
    let row: FlowTreeRow

    var body: some View {
        let details = store.sourceFlowTree.details(of: row)
        VStack(alignment: .leading, spacing: 9) {
            Text("\(details.kind) details").font(.system(size: 12, weight: .semibold))
            Text(details.title).font(.headline).lineLimit(3)
            if let module = details.module {
                Text(module).font(.caption).foregroundStyle(store.moduleColor(module))
            }
            if let location = details.location {
                Text(location).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            }
            ForEach(details.sections) { section in
                Divider()
                Text(section.title).font(.caption).fontWeight(.semibold).foregroundStyle(.secondary)
                if section.lines.isEmpty { Text("None").font(.caption).foregroundStyle(.secondary) }
                ForEach(Array(section.lines.enumerated()), id: \.offset) { _, line in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(line.text)
                            .font(line.isCode ? .system(size: 11, weight: .medium, design: .monospaced) : .system(size: 11))
                        if let note = line.note { Text(note).font(.caption2).foregroundStyle(.secondary) }
                    }
                }
            }
            if let id = row.nodeID, row.kind != .trigger, store.sourceFlowTree.hasFlow(for: id) {
                Button { store.selectTreeRoot(id) } label: { Label("Show as root", systemImage: "arrow.up.to.line") }
                    .controlSize(.small)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(store.studioPanelColor)
        .cornerRadius(8)
    }
}
