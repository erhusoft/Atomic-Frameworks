import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// Quick Add: types to find a library item (or a prefab) and adds it to the selected screen, trigger or step.
@MainActor
struct FlowQuickAddSheet: View {
    @Bindable var store: StudioWorkspaceStore
    @State private var query = ""
    @FocusState private var focused: Bool

    private var items: [DomainFlowLibrarySection.Item] {
        DomainFlowLibrarySection.sections(tab: .all, query: query, collapsed: [], prefabs: store.flowPrefabs,
                                          offering: store.offersFlowItem)
            .flatMap(\.items)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField(placeholder, text: $query)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit { if let first = items.first { add(first) } }
            Text(targetLine).font(.caption).foregroundStyle(.secondary)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(items) { item in
                        Button {
                            add(item)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: item.symbol).foregroundStyle(.green).frame(width: 16)
                                Text(item.title).lineLimit(1)
                                    .foregroundStyle(store.isDarkMode ? Color.white : Color.black)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color.gray.opacity(0.10))
                            .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                    }
                    if items.isEmpty {
                        Text("Nothing in the library matches.").font(.caption).foregroundStyle(.secondary).padding(8)
                    }
                }
            }
            .frame(height: 300)
            HStack {
                Text("Return adds the first match").font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Button("Close") { store.activeSheet = nil }
            }
        }
        .padding(16)
        .frame(width: 420)
        .onAppear { focused = true }
    }

    /// Where the item goes: `Add to Home…`, or `Add after Show Alert…` for a selected action.
    private var placeholder: String {
        guard let id = store.flowSelectionID, let screen = store.userFlow.screens.first(where: { $0.id == store.flowSelectedScreen })
        else { return "Add a screen…" }
        guard let event = screen.events.first(where: { $0.id == store.flowSelectedEvent }) else { return "Add to \(screen.name)…" }
        guard let step = event.steps.first(where: { $0.id == id }), step.isPlanned else { return "Add to \(event.title)…" }
        return store.flowDesign.node(id)?.action == nil ? "Add to \(step.title)…" : "Add after \(step.title)…"
    }

    private var targetLine: String {
        if let step = store.flowSelectedStep, store.flowDesign.node(step)?.action != nil {
            return "Adds a step after the selected one."
        }
        if let step = store.flowSelectedStep, let container = store.flowDesign.container(into: step) {
            switch (container.parent, container.branch) {
            case (nil, _): break
            case (_, .otherwise): return "Adds a step to the selected Else branch."
            case (_, .onComplete): return "Adds a step to the selected On Complete branch."
            case (_, .then): return "Adds a step inside the selected step's branch."
            }
        }
        if store.flowSelectedEvent != nil { return "Adds a step to the selected trigger." }
        if store.flowSelectedScreen != nil { return "Adds a trigger to the selected screen, or a step with a new button." }
        return "Adds a screen. Select a screen or a trigger on the diagram to add to it."
    }

    private func add(_ item: DomainFlowLibrarySection.Item) {
        store.addFlowLibraryItem(item.id, category: .all, afterStep: true)
        if store.flowLibraryError == nil { store.activeSheet = nil }
    }
}

/// "Choose Function…": picks a function of the map for a "Call Function" step.
@MainActor
struct FlowFunctionPickerSheet: View {
    @Bindable var store: StudioWorkspaceStore
    let stepID: String
    @State private var query = ""
    @FocusState private var focused: Bool

    private var choices: [FlowFunctionCatalog.Choice] { store.flowFunctionCatalog().matching(query) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Choose Function").font(.title3).fontWeight(.semibold)
            TextField("Search by name, type or file", text: $query)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit { if let first = choices.first { choose(first) } }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(choices, id: \.id) { choice in
                        Button {
                            choose(choice)
                        } label: {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(choice.title).lineLimit(1)
                                    .foregroundStyle(store.isDarkMode ? Color.white : Color.black)
                                Text(choice.location).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color.gray.opacity(0.10))
                            .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                    }
                    if choices.isEmpty {
                        Text(store.flowFunctionCatalog().isEmpty ? "The map has no functions to call." : "No function matches.")
                            .font(.caption).foregroundStyle(.secondary).padding(8)
                    }
                }
            }
            .frame(height: 320)
            HStack {
                Spacer()
                Button("Cancel") { store.activeSheet = nil }
            }
        }
        .padding(16)
        .frame(width: 480)
        .onAppear { focused = true }
    }

    private func choose(_ choice: FlowFunctionCatalog.Choice) {
        let reference = choice.reference
        let id = stepID
        store.editFlow { design in
            guard let index = design.nodes.firstIndex(where: { $0.id == id }) else { return }
            design.nodes[index].content = .action(.callFunction(function: reference))
        }
        store.activeSheet = nil
    }
}

/// The project's variables, one `name = value` per line, as the expressions may use them.
@MainActor
struct FlowVariablesSheet: View {
    @Bindable var store: StudioWorkspaceStore
    @State private var text = ""
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Project Variables").font(.title3).fontWeight(.semibold)
            Text("One per line as `name = value`. Steps read them in expressions and set them with Set Variable.")
                .font(.caption).foregroundStyle(.secondary)
            TextEditor(text: $text)
                .font(.system(size: 12, design: .monospaced))
                .frame(height: 180)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(error == nil ? Color.gray.opacity(0.3) : Color.red))
            if let error { Text(error).font(.caption).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button("Cancel") { store.activeSheet = nil }
                Button("Apply") { apply() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(18)
        .frame(width: 440)
        .onAppear {
            var variables: [FlowVariable] = []
            if let defined = store.flowDesign.variables { variables = defined }
            text = variables.map { "\($0.name) = \($0.expression)" }.joined(separator: "\n")
        }
    }

    private func apply() {
        do {
            let variables = try FlowVariable.parse(text)
            store.editFlow { $0.variables = variables }
            store.activeSheet = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Asks for a line of text: a new name, a comment or the name of a prefab.
@MainActor
struct FlowTextSheet: View {
    @Bindable var store: StudioWorkspaceStore
    let prompt: FlowTextPrompt
    @State private var text = ""
    @State private var error: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3).fontWeight(.semibold)
            TextField(placeholder, text: $text)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit(apply)
            if let error { Text(error).font(.caption).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button("Cancel") { store.activeSheet = nil }
                    .keyboardShortcut(.cancelAction)
                Button("Save") { apply() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(18)
        .frame(width: 380)
        .onAppear {
            text = store.flowText(for: prompt)
            focused = true
        }
    }

    private var title: String {
        switch prompt {
        case .rename: "Rename"
        case .comment(let id): store.flowDesign.presentation(of: id)?.comment == nil ? "Add Comment" : "Edit Comment"
        case .savePrefab: "Save as Prefab"
        case .renamePrefab: "Rename Prefab"
        }
    }

    private var placeholder: String {
        if case .comment = prompt { return "Why this exists" }
        return "Name"
    }

    private func apply() {
        error = store.answer(prompt, with: text)
        if error == nil { store.activeSheet = nil }
    }
}
