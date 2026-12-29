import Foundation
import GraphViewStudioDomain
import Synchronization
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

@MainActor
struct MemoryGraphCanvasView: View {
    @Bindable var store: StudioWorkspaceStore
    @State private var depth: Double = 1
    @State private var panelExpanded = true
    @State private var showReferenceLabels = true

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                store.studioCanvasColor
                if let node = store.selectedNode {
                    let limit = Int(depth)
                    let layout = store.referenceExplorer.memory(focus: node.id, depth: limit == 5 ? Int.max : limit,
                                                                columnLimit: limit == 5 ? Int.max : 12,
                                                                hiddenModules: store.options.hiddenModules)
                    MemoryDiagram(store: store, layout: layout, focus: node.id, size: proxy.size,
                                  panelExpanded: panelExpanded, showReferenceLabels: showReferenceLabels)
                } else {
                    ContentUnavailableView("Select a node", systemImage: "memorychip",
                                           description: Text("Inspect its incoming and outgoing references."))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                controls.padding(14)
            }
            .clipped()
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 7) {
            Button {
                panelExpanded.toggle()
            } label: {
                HStack {
                    Label("Memory Graph", systemImage: "memorychip").font(.system(size: 12, weight: .semibold))
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    Image(systemName: panelExpanded ? "chevron.up" : "chevron.down")
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            if panelExpanded {
                Text("Depth").font(.caption).fontWeight(.semibold).padding(.top, 4)
                Text(depth == 5 ? "Depth All" : "Depth \(Int(depth))").font(.caption).foregroundStyle(.secondary)
                Slider(value: $depth, in: 1...5, step: 1) { Text("Memory graph depth") }
                    .labelsHidden()
                    .frame(width: 172)
                Toggle("Reference labels", isOn: $showReferenceLabels)
                    .toggleStyle(.checkbox)
                    .font(.caption)
                Text("Legend").font(.caption).fontWeight(.semibold).padding(.top, 4)
                legend("IN  referenced by", color: .blue)
                legend("OUT  references", color: .green)
                legend("SEL  selected", color: store.isDarkMode ? .white : .black)
                legend("Strong cycle", color: .purple)
            }
        }
        .controlSize(.small)
        .padding(11)
        .frame(width: 196)
        .background(store.studioPanelColor)
        .cornerRadius(8)
        .shadow(color: Color.black.opacity(0.16), radius: 11, x: 0, y: 4)
    }

    private func legend(_ title: String, color: Color) -> some View {
        HStack(spacing: 7) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
    }

}

/// The references of a node, around it: a canvas that moves and zooms freely. When another node is chosen, those that
/// were there go to their new place and the others come out of it.
@MainActor
private struct MemoryDiagram: View {
    @Bindable var store: StudioWorkspaceStore
    let layout: MemoryGraphLayout
    let focus: String
    let size: CGSize
    let panelExpanded: Bool
    let showReferenceLabels: Bool

    @State private var motion = GraphMotion()
    @State private var hovered: String?
    @State private var dragStart: CGPoint?

    private struct Card: Identifiable {
        var id: String { card.id }
        let card: MemoryGraphCard
        let direction: String
        /// Where its tile goes, with the diagram centered at zero.
        let place: CGPoint
    }

    private struct Placement: Identifiable {
        var id: String { card.id }
        let card: Card
        let tile: CGRect
        let opacity: Double
    }

    private struct Link: Identifiable, Sendable {
        let id: MemoryGraphReference
        let curve: MemoryReferenceCurve
        let color: Color
        let cycle: Bool
        let dashed: Bool
        let opacity: Double
    }

    /// How the diagram is put on the screen: scaled, then centered.
    private struct Framing: Equatable {
        let fit: Double
        let center: CGPoint
    }

    private static let pitch = 298.0
    private static let rowHeight = 134.0
    private static let plateWidth = 216.0

    private var framing: Framing {
        let compact = size.width < 720
        let inset = compact ? 22.0 : 190.0
        let width = Double(max(0, layout.columns.count - 1)) * Self.pitch + Self.plateWidth
        let height = Double(max(1, layout.columns.map(\.cards.count).max() ?? 1)) * Self.rowHeight + 60
        let fit = max(0.4, min(1, (size.width - inset - 62) / width, (size.height - 40) / height))
        return Framing(fit: fit, center: CGPoint(x: (size.width + inset - 20) / 2,
                                                 y: size.height / 2 + (compact && panelExpanded ? 55 : 13) * fit))
    }

    /// Where the first card of the column at `index` goes.
    private func origin(ofColumn index: Int) -> CGPoint {
        CGPoint(x: (Double(index) - Double(layout.columns.count - 1) / 2) * Self.pitch,
                y: -Double(max(0, layout.columns[index].cards.count - 1)) * Self.rowHeight / 2)
    }

    private var cards: [Card] {
        layout.columns.enumerated().flatMap { index, column in
            let origin = origin(ofColumn: index)
            return column.cards.enumerated().map { row, card in
                let direction = card.id == focus ? "SEL" : card.reachesFocus && card.reachedFromFocus
                    ? "IN·OUT" : column.distance < 0 ? "IN" : "OUT"
                return Card(card: card, direction: direction, place: CGPoint(x: origin.x, y: origin.y + Double(row) * Self.rowHeight))
            }
        }
    }

    var body: some View {
        let cards = cards, framing = framing
        let zoom = framing.fit * store.zoom
        let center = CGPoint(x: framing.center.x + store.panX, y: framing.center.y + store.panY)
        let items = place(cards, zoom: zoom, center: center)
        let near = neighbors
        ZStack(alignment: .topLeading) {
            store.studioCanvasColor
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        let start = dragStart ?? CGPoint(x: store.panX, y: store.panY)
                        dragStart = start
                        store.panX = start.x + value.translation.width
                        store.panY = start.y + value.translation.height
                    }
                    .onEnded { _ in dragStart = nil })
            diagram(items, links: links(items, zoom: zoom, near: near), near: near, zoom: zoom, center: center)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .contentShape(Rectangle())
        .clipped()
        .canvasInput(wheel: { stroke, point in
            if stroke.isPrecise && !stroke.command {
                store.panX += stroke.deltaX
                store.panY += stroke.deltaY
            } else {
                self.zoom(by: stroke.zoomFactor, around: point, framing)
            }
            return true
        }, pinch: { self.zoom(by: $0, around: $1, framing) }, hover: { point in
            let id = point.flatMap { point in
                items.last { $0.tile.insetBy(dx: -8, dy: -4).union($0.tile.offsetBy(dx: 0, dy: 34 * zoom)).contains(point) }?.id
            }
            if id != hovered { hovered = id }
        })
        .onChange(of: cards.map(\.id), initial: true) { follow(cards, framing) }
        .onChange(of: focus) { follow(cards, framing) }
        .task(id: motion.isRunning) { await motion.play() }
        .onAppear { shownFraming = framing }
        .onChange(of: framing) { _, framing in shownFraming = framing }
    }

    private func zoom(by factor: Double, around point: CGPoint, _ framing: Framing) {
        store.zoomCanvas(by: factor, around: point, center: framing.center, range: StudioWorkspaceStore.diagramZoomRange)
    }

    /// The framing the cards were last shown with.
    @State private var shownFraming: Framing?

    /// Takes the cards to their places, from where they are seen now, and centers them.
    private func follow(_ cards: [Card], _ framing: Framing) {
        let ids = cards.map(\.id), places = cards.map(\.place)
        guard ids != motion.ids || places != motion.positions else { return }
        if let shown = shownFraming, !motion.ids.isEmpty {
            let old = shown.fit * store.zoom, pan = CGPoint(x: store.panX, y: store.panY)
            motion.convert { point in
                CGPoint(x: (point.x * old + shown.center.x + pan.x - framing.center.x) / framing.fit,
                        y: (point.y * old + shown.center.y + pan.y - framing.center.y) / framing.fit)
            }
            store.resetViewport()
        }
        let origin = motion.ids.firstIndex(of: focus).map { motion.positions[$0] }
        motion.show(ids, at: places, from: origin ?? .zero, duration: 1.0 / 3)
    }

    /// The card under the pointer and those it refers to or is referred to by, when there is one.
    private var neighbors: Set<String>? {
        guard let hovered else { return nil }
        var near: Set<String> = [hovered]
        for reference in layout.references {
            if reference.from == hovered { near.insert(reference.to) }
            if reference.to == hovered { near.insert(reference.from) }
        }
        return near
    }

    private func place(_ cards: [Card], zoom: Double, center: CGPoint) -> [Placement] {
        let isShown = motion.ids.elementsEqual(cards.lazy.map(\.id)), positions = motion.positions, progress = motion.progress
        return cards.enumerated().map { index, card in
            let place = isShown ? positions[index] : card.place
            let grown = isShown && motion.arrivals.contains(card.id) ? progress : 1
            let side = (card.id == focus ? 74 : 68) * zoom * (0.3 + 0.7 * grown)
            return Placement(card: card, tile: CGRect(x: center.x + place.x * zoom - side / 2, y: center.y + place.y * zoom - side / 2,
                                                      width: side, height: side), opacity: grown)
        }
    }

    private func links(_ items: [Placement], zoom: Double, near: Set<String>?) -> [Link] {
        let frames = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        let incomingSide = Set(layout.columns.filter { $0.distance <= 0 }.flatMap { $0.cards.map(\.id) })
        return layout.references.compactMap { reference -> Link? in
            guard let source = frames[reference.from], let target = frames[reference.to] else { return nil }
            let cycle = layout.isCycle(reference)
            let dimmed = near != nil && reference.from != hovered && reference.to != hovered
            return Link(id: reference, curve: Self.curve(from: source.tile, to: target.tile, zoom: zoom),
                        color: cycle ? (reference.from == reference.to ? .purple : .red)
                            : incomingSide.contains(reference.to) ? .blue : .green,
                        cycle: cycle, dashed: reference.strength == .weak || reference.strength == .unowned,
                        opacity: min(source.opacity, target.opacity) * (dimmed ? 0.12 : 1))
        }
    }

    @ViewBuilder
    private func diagram(_ items: [Placement], links: [Link], near: Set<String>?, zoom: Double, center: CGPoint) -> some View {
        let plateWidth = Self.plateWidth * zoom
        let shown = CGRect(origin: .zero, size: size).insetBy(dx: -plateWidth, dy: -Self.rowHeight * zoom)
        Canvas { context, _ in
            canvasDraws.add(1, ordering: .relaxed)
            for link in links { Self.draw(link, arrows: true, zoom: zoom, context: &context) }
        }
        .allowsHitTesting(false)
        if showReferenceLabels {
            ForEach(links.filter { !$0.id.label.isEmpty && shown.contains($0.curve.midpoint) }) { link in
                Text(link.id.label)
                    .font(.system(size: max(8, 10 * zoom), weight: .medium))
                    .foregroundStyle(link.color)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(store.studioPanelColor)
                    .cornerRadius(9)
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(link.color.opacity(0.55), lineWidth: 1))
                    .opacity(link.opacity)
                    .position(x: link.curve.midpoint.x, y: link.curve.midpoint.y)
                    .allowsHitTesting(false)
            }
        }
        ForEach(Array(layout.columns.enumerated()), id: \.element.id) { index, column in
            let color: Color = column.distance == 0 ? column.cards.first.map { nodeColor($0.node) } ?? .purple
                : column.distance < 0 ? .blue : .green
            let origin = origin(ofColumn: index)
            Text(columnTitle(column))
                .font(.system(size: max(8, 11 * zoom), weight: .bold, design: .monospaced))
                .foregroundStyle(color)
                .frame(width: plateWidth * 0.92, height: 25 * zoom)
                .background(color.opacity(0.12))
                .cornerRadius(6)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(color.opacity(0.48), lineWidth: 1))
                .opacity(motion.progress)
                .position(x: center.x + origin.x * zoom, y: center.y + (origin.y - 80) * zoom)
                .allowsHitTesting(false)
        }
        ForEach(items.filter { shown.intersects($0.tile) }) { item in
            memoryCard(item, zoom: zoom, plateWidth: plateWidth)
                .opacity(item.opacity * (near?.contains(item.id) == false ? 0.3 : 1))
                .position(x: item.tile.midX, y: item.tile.midY + 17 * zoom)
        }
    }

    private func columnTitle(_ column: MemoryGraphColumn) -> String {
        let name = column.distance == 0 ? column.cards.first?.node.moduleName.uppercased() ?? "SELECTED"
            : column.distance < 0 ? "REFERENCED BY" : "REFERENCES"
        let distance = abs(column.distance)
        let title = distance > 1 ? "\(name) · \(distance)" : name
        return column.overflow == 0 ? title : title + " · +\(column.overflow)"
    }

    private func memoryCard(_ item: Placement, zoom: CGFloat, plateWidth: CGFloat) -> some View {
        let node = item.card.card.node
        let color = nodeColor(node)
        let focused = item.card.direction == "SEL"
        let badge: Color = item.card.direction == "IN" ? .blue : item.card.direction == "IN·OUT" ? .orange : .green
        let stroke = focused ? (store.isDarkMode ? Color.white : Color.black) : color.opacity(0.65)
        return Button {
            store.selectedNodeID = item.id
        } label: {
            VStack(spacing: 8 * zoom) {
                Image(systemName: node.symbolName)
                    .font(.system(size: item.tile.width * 0.38, weight: .semibold))
                    .foregroundStyle(focused ? Color.white : color)
                    .frame(width: item.tile.width, height: item.tile.height)
                    .background(color.opacity(focused ? 0.65 : 0.32))
                    .background(store.studioPanelColor)
                    .cornerRadius(14 * zoom)
                    .overlay(RoundedRectangle(cornerRadius: 14 * zoom).stroke(stroke, lineWidth: focused ? 2 : 1))
                    .shadow(color: color.opacity(focused ? 0.45 : 0.25), radius: focused ? 10 : 5)
                    .overlay(alignment: .topTrailing) {
                        Text(item.card.direction)
                            .font(.system(size: max(7, 8 * zoom), weight: .heavy))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 5 * zoom)
                            .padding(.vertical, 2 * zoom)
                            .background(badge)
                            .cornerRadius(8)
                            .offset(x: 5 * zoom, y: -5 * zoom)
                    }
                Text(node.title)
                    .font(.system(size: max(8, 11 * zoom), weight: .semibold, design: .monospaced))
                    .lineLimit(1)
                    .frame(width: plateWidth, height: 26 * zoom)
                    .background(store.studioPanelColor)
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(color.opacity(0.70), lineWidth: 1))
            }
        }
        .buttonStyle(.plain)
        .help("\(item.card.card.role.rawValue.capitalized) · \(item.card.card.incoming) incoming · \(item.card.card.outgoing) outgoing")
        .accessibilityLabel("\(node.title), \(item.card.card.incoming) incoming and \(item.card.card.outgoing) outgoing references")
    }

    private func nodeColor(_ node: DomainNodeSummary) -> Color {
        node.colorOverride?.uiColor ?? store.moduleColor(node.moduleName)
    }

    nonisolated private static func curve(from: CGRect, to: CGRect, zoom: CGFloat) -> MemoryReferenceCurve {
        if from == to {
            let x = from.maxX
            return MemoryReferenceCurve(start: CGPoint(x: x, y: from.midY - 11 * zoom),
                                        control1: CGPoint(x: x + 84 * zoom, y: from.minY - 28 * zoom),
                                        control2: CGPoint(x: x + 84 * zoom, y: from.maxY + 28 * zoom),
                                        end: CGPoint(x: x, y: from.midY + 11 * zoom))
        }
        if from.midX < to.midX {
            let bend = max(30 * zoom, (to.minX - from.maxX) / 2)
            return MemoryReferenceCurve(start: CGPoint(x: from.maxX, y: from.midY),
                                        control1: CGPoint(x: from.maxX + bend, y: from.midY),
                                        control2: CGPoint(x: to.minX - bend, y: to.midY),
                                        end: CGPoint(x: to.minX - 4 * zoom, y: to.midY))
        }
        let bend = max(65 * zoom, abs(from.midX - to.midX) * 0.3)
        return MemoryReferenceCurve(start: CGPoint(x: from.midX, y: from.minY),
                                    control1: CGPoint(x: from.midX + bend, y: from.minY - bend),
                                    control2: CGPoint(x: to.midX + bend, y: to.minY - bend),
                                    end: CGPoint(x: to.midX, y: to.minY - 4 * zoom))
    }

    nonisolated private static func draw(_ link: Link, arrows: Bool, zoom: CGFloat, context: inout GraphicsContext) {
        let curve = link.curve
        var path = Path()
        path.move(to: curve.start)
        path.addCurve(to: curve.end, control1: curve.control1, control2: curve.control2)
        let color = link.color.opacity(0.82 * link.opacity)
        context.stroke(path, with: .color(color),
                       style: StrokeStyle(lineWidth: link.cycle ? 2.4 : 1.4, dash: link.dashed ? [4, 3] : []))
        if arrows {
            let angle = atan2(curve.end.y - curve.control2.y, curve.end.x - curve.control2.x)
            var arrow = Path()
            arrow.move(to: curve.end)
            arrow.addLine(to: CGPoint(x: curve.end.x - 7 * zoom * cos(angle - 0.4), y: curve.end.y - 7 * zoom * sin(angle - 0.4)))
            arrow.addLine(to: CGPoint(x: curve.end.x - 7 * zoom * cos(angle + 0.4), y: curve.end.y - 7 * zoom * sin(angle + 0.4)))
            arrow.closeSubpath()
            context.fill(arrow, with: .color(color))
        }
    }
}
