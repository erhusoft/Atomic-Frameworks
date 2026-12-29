import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

private struct PaletteCommand: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let symbol: String
    let run: @MainActor () -> Void
}

@MainActor
struct CommandPaletteView: View {
    @Bindable var store: StudioWorkspaceStore
    @State private var query: String = ""

    private var allCommands: [PaletteCommand] {
        var list: [PaletteCommand] = StudioMode.allCases.map { mode in
            PaletteCommand(
                id: "mode.\(mode.rawValue)",
                title: "Switch to \(mode.rawValue) Mode",
                subtitle: "View",
                symbol: mode.symbolName,
                run: { store.mode = mode }
            )
        }
        list.append(contentsOf: [
            PaletteCommand(id: "open.swift", title: "Map Swift Code Folder…", subtitle: "Open", symbol: "wand.and.stars", run: {
                store.requestImport(.swiftFolder)
            }),
            PaletteCommand(id: "open.md", title: "Import Markdown Notes Folder…", subtitle: "Open", symbol: "doc.text.magnifyingglass", run: {
                store.requestImport(.markdownFolder)
            }),
            PaletteCommand(id: "open.json", title: "Open Saved JSON Map…", subtitle: "Open", symbol: "folder", run: {
                store.requestImport(.jsonMap)
            }),
            PaletteCommand(id: "node.add", title: "Add New Graph Node", subtitle: "Edit", symbol: "plus.circle", run: {
                store.activeSheet = .addNode
            }),
            PaletteCommand(id: "view.all", title: store.showAllNodes ? "Hide Detailed Declarations" : "Show All Swift Declarations", subtitle: "Filter", symbol: "list.bullet.indent", run: {
                store.toggleShowAllNodes()
            }),
            PaletteCommand(id: "view.hud", title: store.showStatsHUD ? "Hide Render Stats HUD" : "Show Render Stats HUD", subtitle: "Debug", symbol: "gauge.with.dots.needle.67percent", run: {
                store.showStatsHUD.toggle()
            }),
            PaletteCommand(id: "view.reset", title: "Reset Zoom & Pan", subtitle: "Canvas", symbol: "arrow.counterclockwise", run: {
                store.resetViewport()
            }),
            PaletteCommand(id: "view.inspector", title: store.showInspector ? "Hide Inspector" : "Show Inspector", subtitle: "Layout", symbol: "sidebar.right", run: {
                store.showInspector.toggle()
            }),
            PaletteCommand(id: "view.theme", title: store.isDarkMode ? "Switch to Light Appearance" : "Switch to Dark Appearance", subtitle: "Appearance", symbol: store.isDarkMode ? "sun.max" : "moon", run: {
                store.appearance = store.isDarkMode ? .light : .dark
            }),
            PaletteCommand(id: "sample.arch", title: "Load Architecture Demo", subtitle: "Sample", symbol: "square.stack.3d.up", run: {
                store.loadBuiltInSample()
            }),
            PaletteCommand(id: "welcome", title: "Close Map and Return to Welcome", subtitle: "Navigation", symbol: "house", run: {
                store.closeMap()
            }),
        ])
        list.append(contentsOf: [
            PaletteCommand(id: "map.new", title: "New Empty Map", subtitle: "File", symbol: "doc.badge.plus", run: {
                store.newEmptyMap()
            }),
            PaletteCommand(id: "map.save", title: store.fileURL == nil ? "Save Map…" : "Save Map", subtitle: "File", symbol: "square.and.arrow.down", run: {
                store.saveMap()
            }),
            PaletteCommand(id: "map.saveAs", title: "Save Map As…", subtitle: "File", symbol: "square.and.arrow.down.on.square", run: {
                store.activeSheet = .save
            }),
            PaletteCommand(id: "map.export", title: "Export Graph as JSON…", subtitle: "File", symbol: "square.and.arrow.up", run: {
                store.activeSheet = .exportGraph
            }),
            PaletteCommand(id: "map.exportPNG", title: "Export Canvas as PNG…", subtitle: "File", symbol: "photo", run: {
                store.activeSheet = .exportCanvasPNG
            }),
            PaletteCommand(id: "flow.simulator", title: "Open Interaction Simulator…", subtitle: "Flow", symbol: "play.rectangle", run: {
                store.openFlowSimulator()
            }),
            PaletteCommand(id: "map.regenerate", title: "Regenerate from Sources…", subtitle: "Analysis", symbol: "arrow.clockwise", run: {
                store.regenerateFromSources()
            }),
            PaletteCommand(id: "analysis.compiler", title: store.verifiesCallsWithCompiler ? "Turn Off Compiler Verification" : "Verify Calls With the Compiler", subtitle: "Analysis", symbol: "hammer", run: {
                store.verifiesCallsWithCompiler.toggle()
            }),
        ])
        if let node = store.selectedNode {
            list.append(PaletteCommand(id: "type.edit", title: "Edit Node Type…", subtitle: node.typeName, symbol: "paintbrush", run: {
                store.activeSheet = .nodeType(node.typeID)
            }))
            list.append(PaletteCommand(id: "node.edit", title: "Edit Node…", subtitle: node.title, symbol: "pencil", run: {
                store.requestNodeEditor()
            }))
            list.append(PaletteCommand(id: "node.delete", title: "Delete Node…", subtitle: node.title, symbol: "trash", run: {
                store.requestDeleteSelectedNode()
            }))
            list.append(PaletteCommand(id: "node.xcode", title: "Open in Xcode", subtitle: node.title, symbol: "chevron.left.forwardslash.chevron.right", run: {
                store.openSelectedNodeInXcode()
            }))
            if store.pathStartID == nil {
                list.append(PaletteCommand(id: "path.start", title: "Find Path From Selection", subtitle: node.title, symbol: "point.topleft.down.to.point.bottomright.curvepath", run: {
                    store.startPathFromSelection()
                }))
            }
            if !store.connectionsOfSelectedNode.isEmpty {
                list.append(PaletteCommand(id: "connection.edit", title: "Edit Connection…", subtitle: node.title, symbol: "arrow.triangle.swap", run: {
                    store.requestConnectionList(editing: true)
                }))
                list.append(PaletteCommand(id: "connection.delete", title: "Delete Connection…", subtitle: node.title, symbol: "arrow.uturn.backward", run: {
                    store.requestConnectionList(editing: false)
                }))
            }
            if store.canAddPort(to: node.id) {
                list.append(PaletteCommand(id: "port.add", title: "Add Port…", subtitle: node.title, symbol: "plus.circle", run: {
                    store.activeSheet = .addPort(node.id)
                }))
            }
        }
        if store.pathStartID != nil {
            list.append(PaletteCommand(id: "path.clear", title: "Clear Path", subtitle: "Navigation", symbol: "xmark.circle", run: {
                store.clearPath()
            }))
        }
        return list
    }

    private var filteredCommands: [PaletteCommand] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return allCommands }
        let search = ExplorerSearchQuery(trimmed)
        return allCommands.filter {
            search.matches($0.title) || search.matches($0.subtitle)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Type a command…", text: $query)
                    .textFieldStyle(.plain)
                Button("Close") {
                    store.activeSheet = nil
                }
                .controlSize(.small)
            }
            .padding(12)

            Divider()

            ScrollView {
                VStack(spacing: 4) {
                    ForEach(filteredCommands) { command in
                        Button {
                            command.run()
                            if case .commandPalette = store.activeSheet { store.activeSheet = nil }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: command.symbol)
                                    .foregroundStyle(.blue)
                                    .frame(width: 20)
                                Text(command.title)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Text(command.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(Color.gray.opacity(0.08))
                            .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(10)
            }
            .frame(height: 300)
        }
        .frame(width: 480)
    }
}
