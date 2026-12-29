import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

@MainActor
struct MapEditorSheets: View {
    let store: StudioWorkspaceStore

    var body: some View {
        switch store.activeSheet {
        case let .nodeType(id):
            if let type = store.nodeTypes.first(where: { $0.id == id }) {
                NodeTypeEditorSheet(store: store, type: type)
            }
        case let .addPort(id):
            AddPortEditorSheet(store: store, nodeID: id)
        case .save:
            SaveMapEditorSheet(store: store)
        case .exportGraph:
            ExportGraphEditorSheet(store: store)
        case .exportCanvasPNG:
            ExportCanvasSheet(store: store)
        case .flowSimulator:
            FlowSimulatorSheet(store: store)
        case let .mapSelection(regenerating):
            MapSelectionSheet(store: store, regenerating: regenerating)
        case .flowQuickAdd:
            FlowQuickAddSheet(store: store)
        case let .flowFunctionPicker(step):
            FlowFunctionPickerSheet(store: store, stepID: step)
        case .flowVariables:
            FlowVariablesSheet(store: store)
        case let .flowText(prompt):
            FlowTextSheet(store: store, prompt: prompt)
        case let .connectionList(editing):
            ConnectionListSheet(store: store, editing: editing)
        case let .editConnection(connection):
            ConnectionEditorSheet(store: store, existing: connection)
        case .addConnection:
            ConnectionEditorSheet(store: store, existing: nil)
        default:
            EmptyView()
        }
    }
}

@MainActor
private struct NodeTypeEditorSheet: View {
    let store: StudioWorkspaceStore
    let type: DomainNodeTypeAppearance
    @State private var color: String
    @State private var symbol: String
    @State private var shape: GraphNodeShape
    @State private var error: String?

    init(store: StudioWorkspaceStore, type: DomainNodeTypeAppearance) {
        self.store = store
        self.type = type
        _color = State(wrappedValue: type.colorHex ?? "")
        _symbol = State(wrappedValue: type.symbol ?? "")
        _shape = State(wrappedValue: type.shape)
    }

    var body: some View {
        MapEditorForm(title: "Edit Node Type · \(type.name)", error: error, commitTitle: "Apply",
                      cancel: { store.activeSheet = nil }, commit: apply) {
            TextField("Color hex, e.g. #3478F6", text: $color)
                .textFieldStyle(.roundedBorder)
            Picker("Shape", selection: $shape) {
                ForEach(GraphNodeShape.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            TextField("SF Symbol name", text: $symbol)
                .textFieldStyle(.roundedBorder)
            Text("Leave color or symbol empty to use the defaults.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func apply() {
        let color = color.trimmingCharacters(in: .whitespacesAndNewlines)
        let symbol = symbol.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try store.updateNodeType(type.id, colorHex: color.isEmpty ? nil : color,
                                     shape: shape, symbol: symbol.isEmpty ? nil : symbol)
            store.activeSheet = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

@MainActor
private struct AddPortEditorSheet: View {
    let store: StudioWorkspaceStore
    let nodeID: String
    @State private var name = ""
    @State private var error: String?

    var body: some View {
        MapEditorForm(title: "Add Port · \(store.nodeTitle(for: nodeID))", error: error, commitTitle: "Add",
                      cancel: { store.activeSheet = nil }, commit: add) {
            TextField("Port name", text: $name)
                .textFieldStyle(.roundedBorder)
        }
    }

    private func add() {
        do {
            try store.addPort(to: nodeID, named: name)
            store.activeSheet = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

@MainActor
private struct SaveMapEditorSheet: View {
    let store: StudioWorkspaceStore
    @State private var location: String
    @State private var confirmation: URL?
    @State private var error: String?

    init(store: StudioWorkspaceStore) {
        self.store = store
        let name = store.projectName.replacingOccurrences(of: "/", with: "-") + ".json"
        let destination = store.fileURL ?? URL.documentsDirectory.appendingPathComponent(name)
        _location = State(wrappedValue: destination.path)
    }

    var body: some View {
        MapEditorForm(title: "Save Map as JSON", error: error,
                      commitTitle: confirmation == nil ? "Save" : "Replace File",
                      cancel: { store.activeSheet = nil }, commit: save) {
            TextField("Destination path", text: $location)
                .textFieldStyle(.roundedBorder)
                .onChange(of: location) { confirmation = nil; error = nil }
            if let confirmation {
                Text("Replace the existing file “\(confirmation.lastPathComponent)”?")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func save() {
        let path = NSString(string: location.trimmingCharacters(in: .whitespacesAndNewlines)).expandingTildeInPath
        guard path.hasPrefix("/") else {
            error = "Enter an absolute path to a JSON file."
            return
        }
        var destination = URL(fileURLWithPath: path).standardizedFileURL
        if destination.pathExtension.lowercased() != "json" { destination.appendPathExtension("json") }
        if destination != store.fileURL?.standardizedFileURL,
           FileManager.default.fileExists(atPath: destination.path), confirmation != destination {
            confirmation = destination
            error = nil
            return
        }
        do {
            try store.saveMap(to: destination)
            store.activeSheet = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Asks where to write the open map as neutral graph JSON (`.graph.json`), following the save sheet's path field.
@MainActor
private struct ExportGraphEditorSheet: View {
    let store: StudioWorkspaceStore
    @State private var location: String
    @State private var confirmation: URL?
    @State private var error: String?

    init(store: StudioWorkspaceStore) {
        self.store = store
        let name = store.projectName.replacingOccurrences(of: "/", with: "-") + ".graph.json"
        let destination = store.fileURL?.deletingLastPathComponent().appendingPathComponent(name)
            ?? URL.documentsDirectory.appendingPathComponent(name)
        _location = State(wrappedValue: destination.path)
    }

    var body: some View {
        MapEditorForm(title: "Export Graph as JSON", error: error,
                      commitTitle: confirmation == nil ? "Export" : "Replace File",
                      cancel: { store.activeSheet = nil }, commit: export) {
            TextField("Destination path", text: $location)
                .textFieldStyle(.roundedBorder)
                .onChange(of: location) { confirmation = nil; error = nil }
            Text("Neutral graph JSON, the format “Open Existing Map…” reads back.")
                .font(.caption).foregroundStyle(.secondary)
            if let confirmation {
                Text("Replace the existing file “\(confirmation.lastPathComponent)”?")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func export() {
        let path = NSString(string: location.trimmingCharacters(in: .whitespacesAndNewlines)).expandingTildeInPath
        guard path.hasPrefix("/") else {
            error = "Enter an absolute path to a JSON file."
            return
        }
        var destination = URL(fileURLWithPath: path).standardizedFileURL
        if destination.pathExtension.lowercased() != "json" { destination.appendPathExtension("json") }
        if FileManager.default.fileExists(atPath: destination.path), confirmation != destination {
            confirmation = destination
            error = nil
            return
        }
        do {
            try store.exportGraph(to: destination)
            store.activeSheet = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Asks where to write the canvas as a PNG image.
@MainActor
private struct ExportCanvasSheet: View {
    let store: StudioWorkspaceStore
    @State private var location: String
    @State private var confirmation: URL?
    @State private var error: String?

    init(store: StudioWorkspaceStore) {
        self.store = store
        let name = store.projectName.replacingOccurrences(of: "/", with: "-") + ".png"
        let destination = store.fileURL?.deletingPathExtension().appendingPathExtension("png")
            ?? URL.documentsDirectory.appendingPathComponent(name)
        _location = State(wrappedValue: destination.path)
    }

    var body: some View {
        MapEditorForm(title: "Export Canvas as PNG", error: error,
                      commitTitle: confirmation == nil ? "Export" : "Replace File",
                      cancel: { store.activeSheet = nil }, commit: export) {
            TextField("Destination path", text: $location)
                .textFieldStyle(.roundedBorder)
                .onChange(of: location) { confirmation = nil; error = nil }
            Text("The canvas as it looks fitted to its window, at twice the resolution, without its controls.")
                .font(.caption).foregroundStyle(.secondary)
            if let confirmation {
                Text("Replace the existing file “\(confirmation.lastPathComponent)”?")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func export() {
        let path = NSString(string: location.trimmingCharacters(in: .whitespacesAndNewlines)).expandingTildeInPath
        guard path.hasPrefix("/") else {
            error = "Enter an absolute path to a PNG file."
            return
        }
        var destination = URL(fileURLWithPath: path).standardizedFileURL
        if destination.pathExtension.lowercased() != "png" { destination.appendPathExtension("png") }
        if FileManager.default.fileExists(atPath: destination.path), confirmation != destination {
            confirmation = destination
            error = nil
            return
        }
        do {
            try store.exportCanvasPNG(to: destination)
            store.activeSheet = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// The selected node's connections; choosing one edits it, or deletes it when opened for that.
@MainActor
private struct ConnectionListSheet: View {
    let store: StudioWorkspaceStore
    let editing: Bool

    private var connections: [DomainConnectionSummary] { store.connectionsOfSelectedNode }

    var body: some View {
        MapEditorForm(title: editing ? "Edit Connection" : "Delete Connection", error: nil,
                      commitTitle: "Done", cancel: { store.activeSheet = nil },
                      commit: { store.activeSheet = nil }) {
            ForEach(connections) { connection in
                Button {
                    if editing {
                        store.activeSheet = .editConnection(connection)
                    } else {
                        do {
                            try store.removeConnection(connection)
                            store.activeSheet = nil
                        } catch {
                            store.lastError = error.localizedDescription
                        }
                    }
                } label: {
                    HStack {
                        Text("\(store.nodeTitle(for: connection.from)) → \(store.nodeTitle(for: connection.to))")
                            .foregroundStyle(.primary)
                        Spacer()
                        Text(connection.label ?? "")
                            .foregroundStyle(.secondary)
                        Image(systemName: editing ? "pencil" : "trash")
                            .foregroundStyle(editing ? Color.gray : Color.red)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(editing ? "Edit this connection" : "Delete this connection")
            }
        }
    }
}

/// Joins two nodes with a labeled connection, or changes an existing one.
@MainActor
private struct ConnectionEditorSheet: View {
    let store: StudioWorkspaceStore
    let existing: DomainConnectionSummary?
    @State private var from: String
    @State private var to: String
    @State private var label: String
    @State private var error: String?

    init(store: StudioWorkspaceStore, existing: DomainConnectionSummary?) {
        self.store = store
        self.existing = existing
        let first = store.nodes.first?.id ?? ""
        _from = State(wrappedValue: existing?.from ?? store.selectedNodeID ?? first)
        _to = State(wrappedValue: existing?.to ?? first)
        _label = State(wrappedValue: existing?.label ?? "calls")
    }

    private var candidates: [DomainNodeSummary] { store.nodes }

    var body: some View {
        MapEditorForm(title: existing == nil ? "Add Connection" : "Edit Connection", error: error,
                      commitTitle: existing == nil ? "Add" : "Apply",
                      cancel: { store.activeSheet = nil }, commit: commit) {
            Picker("From", selection: $from) {
                ForEach(candidates) { node in
                    Text(node.title).tag(node.id)
                }
            }
            Picker("To", selection: $to) {
                ForEach(candidates) { node in
                    Text(node.title).tag(node.id)
                }
            }
            TextField("Label", text: $label)
                .textFieldStyle(.roundedBorder)
        }
    }

    private func commit() {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard from != to else {
            error = "A connection needs two different nodes."
            return
        }
        guard let existing else {
            store.connect(from: from, to: to, label: trimmed.isEmpty ? "calls" : trimmed)
            store.activeSheet = nil
            return
        }
        do {
            try store.updateConnection(existing, from: from, to: to, label: trimmed.isEmpty ? "calls" : trimmed)
            store.activeSheet = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

@MainActor
private struct MapEditorForm<Fields: View>: View {
    let title: String
    let error: String?
    let commitTitle: String
    let cancel: () -> Void
    let commit: () -> Void
    @ViewBuilder let fields: () -> Fields

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.title3).fontWeight(.semibold)
            fields()
            if let error { Text(error).font(.caption).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button("Cancel", action: cancel)
                Button(commitTitle, action: commit).buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 420)
    }
}
