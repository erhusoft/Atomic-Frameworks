import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

@main
struct GraphViewStudioUIApp: App {
    @State private var store = StudioWorkspaceStore()
    @NSApplicationDelegateAdaptor(StudioAppDelegate.self) private var delegate

    init() {
        // The app opens the map it is launched with itself (see ``StudioAppDelegate``). AppKit would take the path as a
        // document to open, and then SwiftUI does not open the window.
        UserDefaults.standard.register(defaults: ["NSTreatUnknownArgumentsAsOpen": "NO"])
    }

    var body: some Scene {
        WindowGroup(store.documentTitle) {
            StudioRootView(store: store)
                .frame(minWidth: 980, minHeight: 640)
                .background {
                    StudioDelegateLink(delegate: delegate, store: store)
                }
        }
        .defaultSize(width: 1400, height: 850)
        .commands {
            fileCommands
            editCommands
            CommandGroup(after: .sidebar) { viewCommands }
        }
    }
}

extension GraphViewStudioUIApp {
    /// One window holds the one open map: the File menu's New and Open act on it instead of on windows.
    private var fileCommands: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Map") {
                store.newEmptyMap()
            }
            .keyboardShortcut("n")
            Button("Open Map…") {
                store.requestImport(.jsonMap)
            }
            .keyboardShortcut("o")
            Divider()
            Button("Save") {
                store.saveMap()
            }
            .keyboardShortcut("s")
            .disabled(!store.hasOpenedProject)
            Button("Save As…") {
                store.activeSheet = .save
            }
            .keyboardShortcut("s", modifiers: [.command, .shift])
            .disabled(!store.hasOpenedProject)
            Button("Close Map") {
                store.closeMap()
            }
            .keyboardShortcut("w")
            .disabled(!store.hasOpenedProject)
            Divider()
            Button("Map Swift Code…") {
                store.requestImport(.swiftFolder)
            }
            Button("Import Markdown Notes…") {
                store.requestImport(.markdownFolder)
            }
            Button("Export Graph as JSON…") {
                store.activeSheet = .exportGraph
            }
            .keyboardShortcut("e", modifiers: [.command, .shift])
            .disabled(!store.hasOpenedProject)
            Divider()
            Button("Regenerate from Sources…") {
                store.regenerateFromSources()
            }
            // ⌘R renames what is planned and selected in Flow, so the menu lets go of it there.
            .keyboardShortcut(store.canRenameFlowSelection ? nil : KeyboardShortcut("r"))
            .disabled(!store.hasOpenedProject || store.isAnalyzing)
            Button("Skip Compiler Verification") {
                store.skipCompilerStep()
            }
            .keyboardShortcut(".")
            .disabled(!store.isVerifyingCalls)
            Button("Export Canvas as PNG…") {
                store.activeSheet = .exportCanvasPNG
            }
            .disabled(!store.hasOpenedProject)
        }
    }

    private var editCommands: some Commands {
        CommandGroup(after: .pasteboard) {
            Divider()
            Button("Search Nodes") {
                store.showNavigation = true
                store.isSearchFocused = true
            }
            .keyboardShortcut("f")
            .disabled(!store.hasOpenedProject || store.mode == .flow)
            Divider()
            Button("Add Node…") {
                store.activeSheet = .addNode
            }
            .disabled(!store.hasOpenedProject)
            Button("Edit Selected Node…") {
                store.requestNodeEditor()
            }
            .disabled(!store.hasOpenedProject || store.selectedNodeID == nil)
            Button("Delete Selected Node…") {
                store.requestDeleteSelectedNode()
            }
            .disabled(!store.hasOpenedProject || store.selectedNodeID == nil)
            Divider()
            Button("Add Connection…") {
                store.requestAddConnection()
            }
            .disabled(!store.hasOpenedProject || store.nodes.isEmpty)
            Button("Edit Connection…") {
                store.requestConnectionList(editing: true)
            }
            .disabled(!store.hasOpenedProject || store.selectedNodeID == nil)
            Button("Delete Connection…") {
                store.requestConnectionList(editing: false)
            }
            .disabled(!store.hasOpenedProject || store.selectedNodeID == nil)
            Divider()
            Button(store.pathStartID == nil ? "Find Path From Selection" : "Clear Path") {
                if store.pathStartID == nil { store.startPathFromSelection() } else { store.clearPath() }
            }
            .disabled(!store.hasOpenedProject || store.selectedNodeID == nil)
            Button("Open in Xcode") {
                store.openSelectedNodeInXcode()
            }
            .disabled(!store.hasOpenedProject || store.selectedNodeID == nil)
        }
    }

    /// The View menu's studio commands.
    @ViewBuilder
    private var viewCommands: some View {
        Button("Command Palette…") {
            store.activeSheet = .commandPalette
        }
        .keyboardShortcut("k")
        Button("Graph Filters and Settings…") {
            store.showOptionsPopover.toggle()
        }
        .keyboardShortcut("o", modifiers: [.command, .option])
        Divider()
        Button(store.showNavigation ? "Hide Navigation" : "Show Navigation") {
            store.showNavigation.toggle()
        }
        .keyboardShortcut("0")
        Button(store.showInspector ? "Hide Details" : "Show Details") {
            store.showInspector.toggle()
        }
        .keyboardShortcut("0", modifiers: [.command, .option])
        Divider()
        Button(store.showStatsHUD ? "Hide Render Stats HUD" : "Show Render Stats HUD") {
            store.showStatsHUD.toggle()
        }
        .keyboardShortcut("d", modifiers: [.command, .option])
        Divider()
        Menu("Appearance") {
            ForEach(StudioAppearance.allCases) { appearance in
                Button(appearance.title) {
                    store.appearance = appearance
                }
            }
        }
    }
}

struct StudioRootView: View {
    @Bindable var store: StudioWorkspaceStore

    /// What the analysis running now is doing; the compiler step says how it can be skipped.
    @MainActor
    private var analysisBanner: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text(store.analysisProgress.isEmpty ? "Analyzing project…" : store.analysisProgress)
                .font(.caption)
                .lineLimit(2)
            if store.isVerifyingCalls {
                Text("• ⌘. skips the compiler step").font(.caption).foregroundStyle(.secondary)
                Button("Skip") { store.skipCompilerStep() }.controlSize(.small)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(store.studioPanelColor)
        .cornerRadius(8)
        .shadow(radius: 4)
    }

    var body: some View {
        Group {
            if store.hasOpenedProject {
                WorkspaceView(store: store)
            } else {
                WelcomeView(store: store)
            }
        }
        .preferredColorScheme(store.appearance == .automatic ? nil : (store.isDarkMode ? .dark : .light))
        .fileImporter(
            isPresented: $store.isImportingFile,
            allowedContentTypes: store.activeImportKind == .jsonMap ? [.json] : [.folder]
        ) { result in
            switch result {
            case .success(let url):
                store.handleImportedURL(url)
            case .failure(let error):
                store.lastError = error.localizedDescription
            }
        }
        .alert(
            "Save changes to this map?",
            isPresented: Binding(
                get: { store.isConfirmingReplacement },
                set: { if !$0 { store.resolveReplacement(.cancel) } }
            )
        ) {
            Button("Save") { store.resolveReplacement(.save) }
            Button("Don't Save", role: .destructive) { store.resolveReplacement(.discard) }
            Button("Cancel", role: .cancel) { store.resolveReplacement(.cancel) }
        } message: {
            Text("Your changes will be lost if you don't save them.")
        }
        .alert(
            "Delete \(store.nodePendingDeletionTitle ?? "node")?",
            isPresented: Binding(
                get: { store.isConfirmingDeletion },
                set: { if !$0 { store.cancelDeletion() } }
            )
        ) {
            Button("Delete", role: .destructive) { store.confirmDeleteSelectedNode() }
            Button("Cancel", role: .cancel) { store.cancelDeletion() }
        } message: {
            Text("Connections to this node will also be deleted. Source files are not changed.")
        }
        .overlay(alignment: .top) {
            if store.isAnalyzing {
                analysisBanner
                    .padding(.top, 10)
            }
        }
        .alert(
            "Regenerate this map from Swift sources?",
            isPresented: Binding(
                get: { store.isConfirmingRegeneration },
                set: { if !$0 { store.isConfirmingRegeneration = false } }
            )
        ) {
            Button("Regenerate", role: .destructive) { store.confirmRegeneration() }
            Button("Cancel", role: .cancel) { store.isConfirmingRegeneration = false }
        } message: {
            Text("All manual map changes, including saved edits and positions, will be replaced. The source files will not be modified.")
        }
        .alert(
            "Delete the prefab \u{201C}\(store.flowPrefabPendingDeletion ?? "")\u{201D}?",
            isPresented: Binding(
                get: { store.flowPrefabPendingDeletion != nil },
                set: { if !$0 { store.flowPrefabPendingDeletion = nil } }
            )
        ) {
            Button("Delete", role: .destructive) {
                if let name = store.flowPrefabPendingDeletion { store.deleteFlowPrefab(named: name) }
                store.flowPrefabPendingDeletion = nil
            }
            Button("Cancel", role: .cancel) { store.flowPrefabPendingDeletion = nil }
        } message: {
            Text("The copies already in your flows stay as they are.")
        }
        .alert("GraphView Studio", isPresented: Binding(
            get: { store.lastError != nil },
            set: { if !$0 { store.lastError = nil } }
        )) {
            Button("OK") { store.lastError = nil }
        } message: {
            Text(store.lastError ?? "")
        }
    }
}

/// Hands the app's store to the delegate once the scene has built it.
private struct StudioDelegateLink: View {
    let delegate: StudioAppDelegate
    let store: StudioWorkspaceStore

    var body: some View {
        Color.clear
            .onAppear { delegate.bind(store) }
    }
}
