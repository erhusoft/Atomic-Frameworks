import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

@MainActor
struct CallMapTreeView: View {
    @Bindable var store: StudioWorkspaceStore
    @State private var query = ""
    @State private var expanded: Set<BranchKey> = []

    private struct BranchKey: Hashable {
        let direction: CallMapDirection
        let path: [String]
    }

    var body: some View {
        let explorer = store.referenceExplorer
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                TextField("Find a function or file…", text: $query)
                    .textFieldStyle(.roundedBorder)
                Picker("Call Map style", selection: $store.callMapStyle) {
                    ForEach(CallMapNodeStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(width: 235)
                if store.treeShowsCalls && !store.sourceFlowTree.triggers.isEmpty {
                    Button("Trigger Tree") { store.treeShowsCalls = false }
                        .controlSize(.small)
                }
            }
            .padding(10)
            Divider()
            if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                searchResults(explorer)
            }
            if let focus = store.selectedNode {
                ZoomingScrollView(zoom: $store.zoom, range: StudioWorkspaceStore.diagramZoomRange) { scroller in
                    HStack(alignment: .top, spacing: 14 * store.zoom) {
                        branchColumn("Callers", direction: .callers, focus: focus.id, explorer: explorer)
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Selected").font(.system(size: 13 * store.zoom, weight: .bold))
                            callLabel(focus, style: store.callMapStyle, zoom: store.zoom)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.accentColor, lineWidth: 1))
                        }
                        .frame(width: 160 * store.zoom, alignment: .leading)
                        branchColumn("Callees", direction: .callees, focus: focus.id, explorer: explorer)
                    }
                    .padding(12 * store.zoom)
                    .background(Color.clear.contentShape(Rectangle()).gesture(scroller.drag()))
                }
            } else {
                ContentUnavailableView("Select a function or file", systemImage: "point.topleft.down.to.point.bottomright.curvepath",
                                       description: Text("Use the search field or the sidebar to explore calls."))
            }
        }
    }

    private func searchResults(_ explorer: DomainReferenceExplorer) -> some View {
        let matches = explorer.search(query)
        return ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                if matches.isEmpty { Text("No matching nodes").foregroundStyle(.secondary) }
                ForEach(matches) { node in
                    Button {
                        store.selectedNodeID = node.id
                        query = ""
                    } label: {
                        callLabel(node, style: .compact)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        .frame(height: matches.isEmpty ? 36 : min(140, CGFloat(matches.count * 34 + 12)))
    }

    private func branchColumn(_ title: String, direction: CallMapDirection, focus: String,
                              explorer: DomainReferenceExplorer) -> some View {
        let branches = explorer.branches(from: [focus], direction: direction)
        let open = $expanded
        return VStack(alignment: .leading, spacing: 8) {
            Text("\(title) (\(branches.count))").font(.system(size: 13 * store.zoom, weight: .bold))
            if branches.isEmpty {
                Text("No \(title.lowercased())").font(.system(size: 10 * store.zoom)).foregroundStyle(.secondary)
            }
            ForEach(branches) { branch in
                CallMapBranchRow(explorer: explorer, branch: branch, direction: direction, style: store.callMapStyle, zoom: store.zoom,
                                 isExpanded: { open.wrappedValue.contains(BranchKey(direction: direction, path: $0)) },
                                 toggle: { path in
                    let key = BranchKey(direction: direction, path: path)
                    if open.wrappedValue.contains(key) { open.wrappedValue.remove(key) }
                    else { open.wrappedValue.insert(key) }
                }, select: { store.selectedNodeID = $0 })
            }
        }
        .frame(width: 200 * store.zoom, alignment: .leading)
    }
}

@MainActor
private struct CallMapBranchRow: View {
    let explorer: DomainReferenceExplorer
    let branch: CallMapBranch
    let direction: CallMapDirection
    let style: CallMapNodeStyle
    let zoom: Double
    let isExpanded: ([String]) -> Bool
    let toggle: ([String]) -> Void
    let select: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 3) {
                if branch.hasChildren {
                    Button {
                        toggle(branch.path)
                    } label: {
                        Image(systemName: isExpanded(branch.path) ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10 * zoom)).frame(width: 18 * zoom, height: 24 * zoom)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isExpanded(branch.path) ? "Collapse branch" : "Expand branch")
                } else {
                    Color.clear.frame(width: 18 * zoom, height: 24 * zoom)
                }
                Button {
                    select(branch.node.id)
                } label: {
                    callLabel(branch.node, style: style, zoom: zoom)
                }
                .buttonStyle(.plain)
                if branch.repeated {
                    Image(systemName: "arrow.uturn.backward").foregroundStyle(.secondary).help("This node already occurs in the branch")
                }
            }

            if branch.hasChildren && isExpanded(branch.path) {
                ForEach(explorer.branches(from: branch.path, direction: direction)) { child in
                    CallMapBranchRow(explorer: explorer, branch: child, direction: direction, style: style, zoom: zoom,
                                     isExpanded: isExpanded, toggle: toggle, select: select)
                        .padding(.leading, 10 * zoom)
                }
            }
        }
    }
}

@MainActor @ViewBuilder
private func callLabel(_ node: DomainNodeSummary, style: CallMapNodeStyle, zoom: Double = 1) -> some View {
    HStack(alignment: .top, spacing: 6 * zoom) {
        if style != .compact { Image(systemName: node.symbolName).font(.system(size: 13 * zoom)).foregroundStyle(node.color.uiColor) }
        VStack(alignment: .leading, spacing: 3 * zoom) {
            Text(node.title).font(.system(size: 12 * zoom, weight: .semibold)).lineLimit(1)
            if style == .cards {
                Text(node.filePath.isEmpty ? node.moduleName : node.filePath)
                    .font(.system(size: 10 * zoom)).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        Spacer(minLength: 0)
    }
    .padding((style == .cards ? 8 : 4) * zoom)
    .background(style == .cards ? node.color.uiColor.opacity(0.12) : Color.clear)
    .cornerRadius(6)
}
