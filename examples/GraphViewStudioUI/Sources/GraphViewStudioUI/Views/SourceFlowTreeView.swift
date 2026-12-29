import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

@MainActor
struct SourceFlowTreeView: View {
    @Bindable var store: StudioWorkspaceStore
    @State private var presentation: TreePresentation = .diagram
    @State private var expanded: Set<String> = []
    @State private var collapsed: Set<String> = []
    @State private var selectedRow: String?
    @State private var lastClick: (id: String, time: Date)?
    @FocusState private var isFocused: Bool

    private enum TreePresentation: String, CaseIterable {
        case diagram = "Diagram", list = "List"
    }

    private struct Placement: Identifiable, Sendable {
        var id: String { row.id }
        let row: FlowTreeRow
        let bounds: CGRect
        let parent: Int?
    }

    var body: some View {
        let tree = store.sourceFlowTree
        let root = store.treeRootID.flatMap { tree.hasFlow(for: $0) ? $0 : nil } ?? tree.triggers.first?.id
        let rows = root.map { tree.rows(from: $0, expanded: expanded, collapsed: collapsed) } ?? []
        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                Label("Trigger", systemImage: "bolt.fill").foregroundStyle(.orange)
                Picker("Trigger", selection: Binding(
                    get: { root },
                    set: { if let id = $0 { store.selectTreeRoot(id) } }
                )) {
                    ForEach(tree.triggers) { trigger in
                        Text(trigger.title + (trigger.module.map { " · " + $0 } ?? "")).tag(Optional(trigger.id))
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 290)
                Spacer()
               // Button("Call Map") { store.treeShowsCalls = true }
              //      .controlSize(.small)
            }
            .padding(12)

            if rows.isEmpty {
                ContentUnavailableView("No source flow", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
            } else {
                Group {
                    if presentation == .diagram {
                        GeometryReader { proxy in
                            diagram(rows, viewport: proxy.size)
                        }
                    } else {
                        list(rows)
                    }
                }
                .focusable()
                .focusEffectDisabled()
                .focused($isFocused)
                .onKeyPress(phases: [.down, .repeat]) { handle($0, in: rows) ? .handled : .ignored }
            }

            HStack(spacing: 8) {
                Picker("Tree presentation", selection: $presentation) {
                    ForEach(TreePresentation.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 143)
                Button {
                    guard let root else { return }
                    expanded = Set(tree.rows(from: root, openAll: true).filter(\.isExpanded).map(\.id))
                    collapsed.removeAll()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                }
                .accessibilityLabel("Expand All")
                Button {
                    expanded.removeAll()
                    collapsed.removeAll()
                } label: {
                    Image(systemName: "arrow.down.right.and.arrow.up.left")
                }
                .accessibilityLabel("Collapse Branches")
            }
            .controlSize(.small)
            .padding(6)
            .background(store.studioPanelColor)
            .cornerRadius(8)
            .padding(.bottom, 10)
        }
        .background(store.studioCanvasColor)
        .onAppear {
            if store.treeRootID == nil, let root { store.selectTreeRoot(root) }
        }
        .onChange(of: root) { _, _ in
            selectedRow = nil
            expanded.removeAll()
            collapsed.removeAll()
        }
    }

    private func list(_ rows: [FlowTreeRow]) -> some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 5) {
                    ForEach(rows) { row in
                        treeCard(row, zoom: 1)
                            .frame(width: 300, height: 32)
                            .padding(.leading, Double(row.depth) * 20)
                    }
                }
                .padding(14)
            }
            .onChange(of: selectedRow) { _, id in
                if let id { reader.scrollTo(id) }
            }
        }
    }

    // MARK: Keyboard

    /// The arrows go through the rows and open and close them, as Space and Return do.
    private func handle(_ press: KeyPress, in rows: [FlowTreeRow]) -> Bool {
        guard press.modifiers.isDisjoint(with: [.command, .control, .option]), !rows.isEmpty else { return false }
        // Without a selection the trigger, the first row, shows as selected.
        let index = selectedRow.flatMap { id in rows.firstIndex { $0.id == id } } ?? 0
        let row = rows[index]
        switch press.key {
        case .downArrow: select(rows[min(rows.count - 1, index + 1)])
        case .upArrow: select(rows[max(0, index - 1)])
        case .rightArrow: if row.hasChildren && !row.isExpanded { toggle(row) }
        case .leftArrow:
            if row.isExpanded && row.hasChildren { toggle(row) }
            else if let parent = rows[..<index].last(where: { $0.depth < row.depth }) { select(parent) }
        case .space, .return: if row.hasChildren { toggle(row) }
        default: return false
        }
        return true
    }

    private func select(_ row: FlowTreeRow) {
        store.selectTreeRow(row)
        selectedRow = row.id
    }

    /// A second click on a row opens or closes it.
    private func click(_ row: FlowTreeRow) {
        isFocused = true
        let now = Date()
        let isDouble = lastClick.map { $0.id == row.id && now.timeIntervalSince($0.time) < 0.4 } ?? false
        lastClick = isDouble ? nil : (row.id, now)
        select(row)
        if isDouble && row.hasChildren { toggle(row) }
    }

    // MARK: Diagram

    private func diagram(_ rows: [FlowTreeRow], viewport: CGSize) -> some View {
        let zoom = CGFloat(store.zoom)
        let positions = Self.place(rows, zoom: zoom)
        let width = max(viewport.width, (positions.map(\.bounds.maxX).max() ?? 0) + 20)
        let height = max(viewport.height, (positions.map(\.bounds.maxY).max() ?? 0) + 20)
        return ZoomingScrollView(zoom: $store.zoom, range: StudioWorkspaceStore.diagramZoomRange) { scroller in
            ZStack(alignment: .topLeading) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { isFocused = true }
                    .gesture(scroller.drag())
                Canvas { context, _ in
                    for item in positions {
                        guard let parent = item.parent else { continue }
                        let origin = positions[parent].bounds
                        let start = CGPoint(x: origin.maxX, y: origin.midY)
                        let end = CGPoint(x: item.bounds.minX, y: item.bounds.midY)
                        let bend = (end.x - start.x) / 2
                        let color = Self.tint(item.row.kind)
                        var link = Path()
                        link.move(to: start)
                        link.addCurve(to: end, control1: CGPoint(x: start.x + bend, y: start.y),
                                      control2: CGPoint(x: end.x - bend, y: end.y))
                        context.stroke(link, with: .color(color.opacity(0.66)), lineWidth: 1.2)
                        var arrow = Path()
                        arrow.move(to: end)
                        arrow.addLine(to: CGPoint(x: end.x - 5 * zoom, y: end.y - 3 * zoom))
                        arrow.addLine(to: CGPoint(x: end.x - 5 * zoom, y: end.y + 3 * zoom))
                        arrow.closeSubpath()
                        context.fill(arrow, with: .color(color.opacity(0.75)))
                    }
                }
                .allowsHitTesting(false)
                ForEach(positions) { item in
                    treeCard(item.row, zoom: zoom)
                        .frame(width: item.bounds.width, height: item.bounds.height)
                        .position(x: item.bounds.midX, y: item.bounds.midY)
                }
            }
            .frame(width: width, height: height)
            .onChange(of: selectedRow) { _, id in
                if let place = positions.first(where: { $0.id == id }) { scroller.reveal(place.bounds) }
            }
        }
    }

    private static func place(_ rows: [FlowTreeRow], zoom: CGFloat) -> [Placement] {
        var ancestors: [Int] = []
        var parents = [Int?](repeating: nil, count: rows.count)
        var children = [[Int]](repeating: [], count: rows.count)
        for (index, row) in rows.enumerated() {
            while ancestors.count > row.depth { ancestors.removeLast() }
            if let parent = ancestors.last {
                parents[index] = parent
                children[parent].append(index)
            }
            ancestors.append(index)
        }

        var ordinates = [CGFloat](repeating: 0, count: rows.count)
        var nextLeaf = CGFloat(children.filter(\.isEmpty).count - 1)
        for index in rows.indices.reversed() {
            if let first = children[index].first, let last = children[index].last {
                ordinates[index] = (ordinates[first] + ordinates[last]) / 2
            } else {
                ordinates[index] = nextLeaf
                nextLeaf -= 1
            }
        }
        let widths = rows.map { row in
            let characters = row.title.count + (row.owner?.count ?? 0)
            return min(CGFloat(330), max(155, CGFloat(57 + characters * 7 + (row.module?.count ?? 0) * 5)))
        }
        var columnWidths: [Int: CGFloat] = [:]
        for (index, row) in rows.enumerated() {
            columnWidths[row.depth] = max(columnWidths[row.depth, default: 0], widths[index])
        }
        var columnOrigins: [Int: CGFloat] = [:]
        var left: CGFloat = 16
        for depth in columnWidths.keys.sorted() {
            columnOrigins[depth] = left
            left += columnWidths[depth, default: 0] + 54
        }
        return rows.indices.map { index in
            let row = rows[index]
            let bounds = CGRect(x: columnOrigins[row.depth, default: 16] * zoom,
                                y: (18 + ordinates[index] * 49) * zoom, width: widths[index] * zoom, height: 36 * zoom)
            return Placement(row: row, bounds: bounds, parent: parents[index])
        }
    }

    private func treeCard(_ row: FlowTreeRow, zoom: CGFloat) -> some View {
        let color = Self.tint(row.kind)
        let selected = selectedRow == row.id || (selectedRow == nil && row.kind == .trigger)
        return HStack(spacing: 6 * zoom) {
            Button {
                click(row)
            } label: {
                HStack(spacing: 5 * zoom) {
                    Image(systemName: Self.symbol(row.kind)).foregroundStyle(color).fixedSize()
                    Text(row.owner.map { $0 + "." + row.title } ?? row.title)
                        .font(.system(size: 11.5 * zoom, weight: .medium, design: .monospaced))
                        .lineLimit(1)
                        .layoutPriority(1)
                    if let module = row.module {
                        let moduleColor = store.moduleColor(module)
                        Text(module)
                            .font(.system(size: 9 * zoom, weight: .semibold))
                            .foregroundStyle(moduleColor)
                            .lineLimit(1)
                            .padding(.horizontal, 5 * zoom)
                            .background(moduleColor.opacity(0.14))
                            .cornerRadius(8)
                            .fixedSize()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if row.hasChildren {
                Button {
                    toggle(row)
                } label: {
                    Image(systemName: row.isExpanded ? "minus.circle" : "plus.circle")
                        .font(.system(size: 14 * zoom))
                        .foregroundStyle(color)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(row.isExpanded ? "Collapse branch" : "Expand branch")
            }
        }
        .padding(.horizontal, 8 * zoom)
        .background(color.opacity(selected ? 0.16 : 0.07))
        .background(store.studioPanelColor)
        .cornerRadius(8)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? Color.green : color.opacity(0.65), lineWidth: selected ? 2 : 1))
    }

    private func toggle(_ row: FlowTreeRow) {
        if row.isExpanded {
            expanded.remove(row.id)
            collapsed.insert(row.id)
        } else {
            collapsed.remove(row.id)
            expanded.insert(row.id)
        }
    }

    nonisolated private static func tint(_ kind: FlowTreeRow.Kind) -> Color {
        switch kind {
        case .trigger: .orange
        case .condition: .orange
        case .branch: .gray
        case .action, .candidate: .green
        case .recursion: .purple
        }
    }

    nonisolated private static func symbol(_ kind: FlowTreeRow.Kind) -> String {
        switch kind {
        case .trigger: "bolt.fill"
        case .condition: "diamond.fill"
        case .branch: "arrow.turn.down.right"
        case .action, .candidate: "arrow.right.circle.fill"
        case .recursion: "arrow.triangle.2.circlepath"
        }
    }
}
