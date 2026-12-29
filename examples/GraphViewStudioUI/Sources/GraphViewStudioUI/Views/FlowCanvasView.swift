import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

@MainActor
struct FlowCanvasView: View {
    @Bindable var store: StudioWorkspaceStore
    nonisolated fileprivate static let navigationColor = Color(red: 0.055, green: 0.61, blue: 0.75)
    nonisolated fileprivate static let plannedColor = Color.pink

    /// What a drag on the diagram is doing.
    private enum Drag: Equatable {
        case card(String, by: CGSize)
        /// A link drawn from a trigger or a step to a point of the flow, and the screen it would open.
        case link(String, to: CGPoint, target: String?)
        /// It began on nothing that can be dragged.
        case nothing
    }

    @State private var drag: Drag?
    /// Where the library item over the diagram would go.
    @State private var hover: DomainUserFlow.DropTarget?
    @State private var lastClick: (id: String, time: Date)?
    /// The zoom the cards are laid out for. While the diagram zooms it is this drawing that grows, in one piece.
    @State private var drawnZoom = 1.0
    @FocusState private var isFocused: Bool

    /// Where the flow is drawn: a point of it is scaled, then offset.
    private struct Placement {
        let zoom: CGFloat
        let offset: CGPoint

        func view(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x * zoom + offset.x, y: point.y * zoom + offset.y) }
        func view(_ rect: CGRect) -> CGRect {
            CGRect(origin: view(rect.origin), size: CGSize(width: rect.width * zoom, height: rect.height * zoom))
        }
        func flow(_ point: CGPoint) -> CGPoint { CGPoint(x: (point.x - offset.x) / zoom, y: (point.y - offset.y) / zoom) }
    }

    var body: some View {
        let flow = store.userFlow
        if flow.screens.isEmpty {
            FlowDemoView(store: store)
        } else {
            GeometryReader { proxy in
                VStack(spacing: 0) {
                    flowHeader(flow)
                    ScrollViewReader { reader in
                        ZoomingScrollView(zoom: $store.zoom, range: Self.zoomRange,
                                          fixedPoint: CGPoint(x: 12, y: Self.topMargin(proxy.size))) { scroller in
                            diagram(flow, viewport: proxy.size, scroller: scroller)
                        }
                        .onChange(of: store.flowRevealedScreen) {
                            guard let id = store.flowRevealedScreen else { return }
                            store.flowRevealedScreen = nil
                            // Once the card that was just added has its place.
                            Task { @MainActor in withAnimation { reader.scrollTo(id) } }
                        }
                    }
                    .focusable()
                    .focusEffectDisabled()
                    .focused($isFocused)
                    .onKeyPress(phases: .down) { press in handle(press) ? .handled : .ignored }
                    .onChange(of: store.activeSheet == nil) {
                        // The keyboard stays on the diagram: A opens Quick Add again, Delete removes what was added.
                        if store.activeSheet == nil { isFocused = true }
                    }
                    .onChange(of: store.flowSelectionID) {
                        // What comes from the library, or is chosen in the inspector, is then edited with the keys too.
                        if store.activeSheet == nil && store.flowSelectionID != nil { isFocused = true }
                    }
                    zoomBar(flow, viewport: proxy.size)
                }
                .background(store.studioCanvasColor)
            }
        }
    }

    // MARK: Keyboard

    /// A quick add, D disable, Return collapse and Delete, for what is selected.
    private func handle(_ press: KeyPress) -> Bool {
        guard press.modifiers.isDisjoint(with: [.command, .control, .option]) else { return false }
        if press.characters.lowercased() == "a" {
            store.activeSheet = .flowQuickAdd
            return true
        }
        guard let id = store.flowSelectionID else { return false }
        // The Delete key of a Mac types another character than the one SwiftUI calls `.delete`.
        if press.key == .delete || press.key == KeyEquivalent("\u{7F}") || press.key == .deleteForward {
            guard store.canRemoveFlowItem(id) else { return false }
            store.removeFlowItem(id)
            return true
        }
        if press.characters.lowercased() == "d", store.isPlannedFlowInteraction(id) {
            store.toggleFlowItemDisabled(id)
            return true
        }
        // The keypad's Enter types another character than Return.
        if press.key == .return || press.characters == "\u{3}", canCollapse(id) {
            store.toggleFlowItemCollapsed(id)
            return true
        }
        return false
    }

    private func canCollapse(_ id: String) -> Bool {
        store.isPlannedFlowInteraction(id) || FlowDesign.owner(ofBranch: id) != nil
    }

    // MARK: Header

    private func flowHeader(_ flow: DomainUserFlow) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "macwindow").foregroundStyle(.green)
            Text("User flow").fontWeight(.semibold).fixedSize()
            Text(flow.summary).lineLimit(1).foregroundStyle(.secondary).layoutPriority(1).help(flow.summary)
            Button {
                store.activeSheet = .flowQuickAdd
            } label: {
                Label("Quick Add", systemImage: "plus.viewfinder")
            }
            .keyboardShortcut("a", modifiers: [.command, .shift])
            .help("Add a screen, trigger or step to what is selected (A)")
            Button {
                store.openFlowSimulator()
            } label: {
                Label("Simulator", systemImage: "play.rectangle")
            }
            .help("Run the planned interactions on a virtual clock")
            headerTool("New Screen", symbol: "plus.rectangle.portrait") {
                store.deselectFlow()
                store.addFlowLibraryItem("screen.blank", category: .screens)
            }
            headerTool("Variables…", symbol: "x.squareroot") { store.activeSheet = .flowVariables }
            headerTool("Reset Layout", symbol: "arrow.counterclockwise") { store.resetFlowLayout() }
                .disabled(store.flowPositions.isEmpty)
            Spacer(minLength: 4)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(DomainUserFlow.Link.Kind.allCases.filter { $0 != .launch }, id: \.self) { kind in
                        HStack(spacing: 3) {
                            Text(kind == .navigation || kind == .action ? "━" : "┄")
                                .foregroundStyle(Self.color(kind))
                            Text(kind.rawValue).foregroundStyle(.secondary)
                        }
                        .fixedSize()
                    }
                }
            }
            .frame(maxWidth: 320)
        }
        .font(.system(size: 10))
        .padding(12)
    }

    private func headerTool(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol) }
            .help(title)
            .accessibilityLabel(title)
    }

    private func zoomBar(_ flow: DomainUserFlow, viewport: CGSize) -> some View {
        HStack(spacing: 10) {
            Button("−") { store.zoom = max(Self.zoomRange.lowerBound, store.zoom / 1.2) }.accessibilityLabel("Zoom out")
            ZoomLabel(store: store)
            Button("+") { store.zoom = min(Self.zoomRange.upperBound, store.zoom * 1.2) }.accessibilityLabel("Zoom in")
            Divider().frame(height: 14)
            Button("Fit") {
                let widthFit = max(1, viewport.width - 32) / max(1, flow.size.width)
                let heightFit = max(1, viewport.height - 105) / max(1, flow.size.height)
                store.zoom = max(0.30, min(1, min(widthFit, heightFit) / 0.72))
            }
            Button("Reset") { store.resetViewport() }
        }
        .buttonStyle(.plain)
        .font(.system(size: 11, weight: .medium))
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(store.studioPanelColor)
        .cornerRadius(8)
        .padding(.bottom, 9)
    }

    // MARK: Diagram

    private static let zoomRange = 0.30...2.8
    private static func topMargin(_ viewport: CGSize) -> CGFloat { min(96, viewport.height * 0.12) }

    private static func placement(of flow: DomainUserFlow, zoom: Double, viewport: CGSize) -> Placement {
        let zoom = CGFloat(0.72 * zoom)
        return Placement(zoom: zoom, offset: CGPoint(x: 12 - flow.origin.x * zoom, y: topMargin(viewport) - flow.origin.y * zoom))
    }

    private static func size(of flow: DomainUserFlow, zoom: Double, viewport: CGSize) -> CGSize {
        let zoom = CGFloat(0.72 * zoom)
        return CGSize(width: max(viewport.width, flow.size.width * zoom + 32),
                      height: max(200, flow.size.height * zoom + topMargin(viewport) + 18, viewport.height - 100))
    }

    private func diagram(_ kept: DomainUserFlow, viewport: CGSize, scroller: CanvasScroller) -> some View {
        let flow = if case let .card(id, offset)? = drag { kept.moving(id, by: offset) } else { kept }
        let placement = Self.placement(of: flow, zoom: drawnZoom, viewport: viewport)
        let zoom = placement.zoom
        let size = Self.size(of: flow, zoom: drawnZoom, viewport: viewport)
        let (width, height) = (size.width, size.height)
        let selection = store.flowSelectionID
        return ZoomedDrawing(store: store, drawnZoom: $drawnZoom, fixedPoint: CGPoint(x: 12, y: Self.topMargin(viewport)),
                             drawnSize: size, size: { Self.size(of: flow, zoom: $0, viewport: viewport) }) {
            ZStack(alignment: .topLeading) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        store.deselectFlow()
                        isFocused = true
                    }
                Canvas { context, _ in
                    for link in flow.links {
                        Self.draw(link, selected: link.touches(selection), zoom: zoom, offset: placement.offset, in: &context)
                    }
                }
                .frame(width: width, height: height)
                .allowsHitTesting(false)
                if let launch = flow.launchFrame {
                    let frame = placement.view(launch)
                    Text("App start").font(.system(size: max(9, 14 * zoom), weight: .semibold))
                        .frame(width: frame.width, height: frame.height)
                        .background(Color.orange.opacity(0.12))
                        .cornerRadius(14)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.orange.opacity(0.75), lineWidth: 1))
                        .position(x: frame.midX, y: frame.midY)
                }
                ForEach(flow.screens) { screen in
                    let frame = placement.view(screen.frame)
                    screenCard(screen, isStart: flow.startScreen == screen.id, zoom: zoom)
                        .frame(width: frame.width, height: frame.height)
                        .id(screen.id)
                        .position(x: frame.midX, y: frame.midY)
                }
                pendingLink(flow, placement: placement)
                    .frame(width: width, height: height)
                    .allowsHitTesting(false)
            }
            .frame(width: width, height: height)
            .simultaneousGesture(dragging(kept, placement: placement))
            .simultaneousGesture(scroller.drag { drag == .nothing })
            .onDrop(of: [.text], delegate: FlowDropDelegate(store: store, hover: $hover, point: placement.flow))
        } over: { now in
            // The tools keep their size while the diagram grows under them.
            if drag == nil, let selection, let screen = flow.screens.first(where: { $0.id == store.flowSelectedScreen }) {
                selectionBar(selection, on: screen, beside: Self.placement(of: flow, zoom: now, viewport: viewport).view(screen.frame),
                             width: Self.size(of: flow, zoom: now, viewport: viewport).width)
            }
        }
    }

    /// Moves the card a drag begins on, or draws a link when it begins on a port.
    private func dragging(_ flow: DomainUserFlow, placement: Placement) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                let start = placement.flow(value.startLocation), point = placement.flow(value.location)
                switch drag {
                case .nothing?: break
                case let .link(source, _, _)?:
                    drag = .link(source, to: point, target: flow.screen(at: point)?.id)
                case let .card(id, _)?:
                    drag = .card(id, by: CGSize(width: point.x - start.x, height: point.y - start.y))
                case nil:
                    if let source = flow.port(near: start, reach: 11) {
                        drag = .link(source, to: point, target: flow.screen(at: point)?.id)
                    } else if let screen = flow.screen(at: start) {
                        drag = .card(screen.id, by: CGSize(width: point.x - start.x, height: point.y - start.y))
                    } else {
                        drag = .nothing
                    }
                }
            }
            .onEnded { _ in
                switch drag {
                case let .card(id, offset)?: store.moveFlowScreen(id, by: offset)
                case let .link(source, _, target?)?: store.linkFlow(from: source, to: target)
                default: break
                }
                isFocused = true
                // The release may also press the button the drag began on: it still finds the drag under way.
                DispatchQueue.main.async { drag = nil }
            }
    }

    private func pendingLink(_ flow: DomainUserFlow, placement: Placement) -> some View {
        let drag = drag
        return Canvas { context, _ in
            guard case let .link(source, end, _)? = drag, let port = flow.port(of: source) else { return }
            let from = placement.view(port), to = placement.view(end)
            var path = Path()
            path.move(to: from)
            path.addLine(to: to)
            context.stroke(path, with: .color(Self.plannedColor), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            context.fill(Path(ellipseIn: CGRect(x: to.x - 4, y: to.y - 4, width: 8, height: 8)), with: .color(Self.plannedColor))
        }
        .overlay(alignment: .topLeading) {
            if case let .canvas(corner)? = hover {
                let place = placement.view(CGRect(x: corner.x, y: corner.y, width: 250, height: 90))
                RoundedRectangle(cornerRadius: 9)
                    .stroke(Self.plannedColor, style: StrokeStyle(lineWidth: 1.6, dash: [6, 4]))
                    .frame(width: place.width, height: place.height)
                    .offset(x: place.minX, y: place.minY)
            }
        }
    }

    // MARK: Selecting

    /// Selects a row or a card. A second click opens a trigger of the code in Tree, and collapses a planned step.
    private func click(_ id: String) {
        // The end of a drag is not a click.
        guard drag == nil else { return }
        isFocused = true
        let now = Date()
        let isDouble = lastClick.map { $0.id == id && now.timeIntervalSince($0.time) < 0.4 } ?? false
        lastClick = isDouble ? nil : (id, now)
        store.selectFlow(id: id)
        guard isDouble, let place = store.userFlow.place(of: id), place.event != nil else { return }
        if place.step == nil { store.openFlowEventInTree(id) }
        else if canCollapse(id) { store.toggleFlowItemCollapsed(id) }
    }

    private func isHovered(_ id: String) -> Bool {
        if case let .link(_, _, target)? = drag { return target == id }
        return hover?.id == id
    }

    // MARK: Cards

    private func screenCard(_ screen: DomainUserFlow.Screen, isStart: Bool, zoom: CGFloat) -> some View {
        let selected = store.flowSelectedScreen == screen.id
        let headingHeight = (screen.events.first?.frame.minY ?? screen.frame.minY + 42) - screen.frame.minY
        let accent = screen.isPlanned ? Self.plannedColor : Self.navigationColor
        let border: Color = selected || isHovered(screen.id) ? .green
            : screen.isPlanned ? Self.plannedColor.opacity(0.8) : .gray.opacity(0.23)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                click(screen.id)
            } label: {
                HStack(spacing: 5 * zoom) {
                    Image(systemName: "macwindow").foregroundStyle(accent).fixedSize()
                    Text(screen.name).fontWeight(.semibold).lineLimit(1).layoutPriority(1)
                    if let module = screen.module ?? (screen.isPlanned ? "Planned" : nil) {
                        Text(module).font(.system(size: max(7, 10 * zoom), weight: .semibold))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 5 * zoom)
                            .background(accent.opacity(0.13))
                            .cornerRadius(6)
                            .fixedSize()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10 * zoom)
                .frame(height: headingHeight * zoom)
                .background(Color.gray.opacity(0.06))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .contextMenu { menu(for: screen.id) }
            if screen.events.isEmpty {
                Text("No events").font(.system(size: max(7, 11.5 * zoom))).foregroundStyle(.secondary)
                    .padding(.horizontal, 12 * zoom).padding(.top, 6 * zoom)
            }
            ForEach(screen.events) { event in
                eventRow(event, zoom: zoom)
                ForEach(event.steps) { step in
                    stepRow(step, zoom: zoom)
                        .padding(.leading, (step.frame.minX - screen.frame.minX) * zoom)
                        .padding(.trailing, 6 * zoom)
                }
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: max(8, 13 * zoom)))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(screen.isPlanned ? Self.plannedColor.opacity(0.06) : Color.clear)
        .background(store.isDarkMode ? store.studioPanelColor : Color(white: 0.98))
        .cornerRadius(9)
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(border, style: StrokeStyle(
            lineWidth: selected || isHovered(screen.id) ? 1.6 : screen.isPlanned ? 1.2 : 0.8,
            dash: screen.isPlanned && !selected ? [6, 4] : [])))
        .overlay(alignment: .topLeading) { ports(of: screen, zoom: zoom) }
        .overlay(alignment: .topLeading) {
            if isStart {
                Label("Start", systemImage: "flag.fill")
                    .font(.system(size: max(7, 10 * zoom), weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7 * zoom).padding(.vertical, 2 * zoom)
                    .background(Self.plannedColor)
                    .cornerRadius(8)
                    .fixedSize()
                    .offset(x: 10 * zoom, y: -10 * zoom)
                    .allowsHitTesting(false)
            }
        }
    }

    /// Where links leave the card: full when they lead somewhere, empty where one can be drawn.
    private func ports(of screen: DomainUserFlow.Screen, zoom: CGFloat) -> some View {
        let side = max(5, 8 * zoom)
        let steps = screen.events.flatMap(\.steps).filter(\.takesTarget)
        return ZStack(alignment: .topLeading) {
            ForEach(screen.events) { event in
                let color = event.isPlanned ? Self.plannedColor : event.navigates ? Self.navigationColor : Color.green
                port(filled: event.leads, color: event.leads ? color : .gray.opacity(0.7), side: side)
                    .offset(x: screen.frame.width * zoom - side / 2, y: (event.frame.midY - screen.frame.minY) * zoom - side / 2)
            }
            ForEach(steps) { step in
                port(filled: step.hasTarget, color: Self.plannedColor, side: side)
                    .offset(x: screen.frame.width * zoom - side / 2, y: (step.frame.midY - screen.frame.minY) * zoom - side / 2)
            }
        }
        .allowsHitTesting(false)
    }

    private func port(filled: Bool, color: Color, side: CGFloat) -> some View {
        Circle().fill(filled ? color : store.studioCanvasColor)
            .overlay(Circle().stroke(color, lineWidth: 1))
            .frame(width: side, height: side)
    }

    private func eventRow(_ event: DomainUserFlow.Event, zoom: CGFloat) -> some View {
        let selected = store.flowSelectedEvent == event.id
        let open = event.showsSource
        let tint: Color = event.isPlanned ? Self.plannedColor : event.navigates ? Self.navigationColor : .green.opacity(0.85)
        let status = (event.isDisabled ? " · Disabled" : event.isCollapsed ? " · …" : "") + (event.comment == nil ? "" : " · 💬")
        return HStack(spacing: 4 * zoom) {
            Button {
                click(event.id)
            } label: {
                HStack(spacing: 5 * zoom) {
                    Image(systemName: Self.eventIcon(event.kind)).foregroundStyle(tint).fixedSize()
                    Text(event.title + status).lineLimit(1).layoutPriority(1)
                        .foregroundStyle(event.isDisabled ? Color.gray : event.isPlanned ? Self.plannedColor : store.isDarkMode ? .white : .black)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: event.frame.height * zoom)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(event.comment ?? event.title)
            if event.canExpand {
                Button {
                    if drag == nil { store.toggleFlowActions(for: event.id) }
                } label: {
                    Image(systemName: open ? "chevron.down" : "chevron.right").foregroundStyle(.secondary)
                        .frame(width: 16 * zoom, height: event.frame.height * zoom)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(open ? "Collapse actions" : "Expand actions")
            }
        }
        .font(.system(size: max(7, 11.5 * zoom), design: .monospaced))
        .padding(.leading, 7 * zoom)
        .padding(.trailing, 10 * zoom)
        .frame(height: event.frame.height * zoom)
        .background(isHovered(event.id) ? Color.green.opacity(0.35) : selected ? Color.green.opacity(0.13) : Color.clear)
        .contextMenu { menu(for: event.id) }
    }

    private func stepRow(_ step: DomainUserFlow.Step, zoom: CGFloat) -> some View {
        let chosen = store.flowSelectedStep == step.id
        let tint: Color = step.isDisabled ? .gray : step.style == .condition ? .orange : .purple
        let status = (step.isCollapsed ? " · …" : "") + (step.comment == nil ? "" : " · 💬")
        return Button {
            click(step.id)
        } label: {
            HStack(spacing: 4 * zoom) {
                Image(systemName: step.symbol).foregroundStyle(tint.opacity(0.74))
                Text(step.title + status).lineLimit(1)
                    .foregroundStyle(step.isDisabled ? Color.gray : store.isDarkMode ? .white : .black)
            }
            .font(.system(size: max(7, 10.5 * zoom), weight: step.style == .action ? .regular : .semibold, design: .monospaced))
            .padding(.horizontal, 4 * zoom)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: step.frame.height * zoom)
            .background(tint.opacity(isHovered(step.id) ? 0.45 : chosen ? 0.30 : 0.08))
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(
                step.isPlanned ? Self.plannedColor.opacity(0.35) : Color.clear, style: StrokeStyle(lineWidth: 0.8, dash: [3, 2])))
            .cornerRadius(3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(step.comment ?? step.title)
        .contextMenu { menu(for: step.id) }
    }

    // MARK: Commands on the selection

    @ViewBuilder
    private func menu(for id: String) -> some View {
        let design = store.flowDesign
        let place = store.userFlow.place(of: id)
        let isBranch = FlowDesign.owner(ofBranch: id) != nil
        if let place, place.event == nil {
            if design.startScreen == id {
                Button("Clear Start Screen", systemImage: "flag.slash") { store.editFlow { $0.setStartScreen(nil) } }
            } else {
                Button("Set as Start Screen", systemImage: "flag") { store.editFlow { $0.setStartScreen(id) } }
            }
            Button("Add Trigger…", systemImage: "plus") {
                store.selectFlow(id: id)
                store.activeSheet = .flowQuickAdd
            }
        }
        if let event = store.userFlow.screens.flatMap(\.events).first(where: { $0.id == id }) {
            if event.canExpand {
                Button(event.showsSource ? "Hide Code Steps" : "Show Code Steps",
                       systemImage: event.showsSource ? "chevron.down" : "chevron.right") { store.toggleFlowActions(for: id) }
            }
            if !event.isPlanned {
                Button("Open in Tree", systemImage: "list.bullet.indent") { store.openFlowEventInTree(id) }
            }
        }
        if let place, place.step == nil {
            Button("Save as Prefab…", systemImage: "shippingbox") { store.activeSheet = .flowText(.savePrefab(id)) }
        }
        if store.isPlannedFlowInteraction(id) {
            let presentation = design.presentation(of: id)
            Divider()
            Button("Duplicate", systemImage: "plus.square.on.square") { store.duplicateFlowItem(id) }
            Button("Rename…", systemImage: "pencil") { store.activeSheet = .flowText(.rename(id)) }
            Button(presentation?.disabled == true ? "Enable" : "Disable", systemImage: "power") { store.toggleFlowItemDisabled(id) }
            Button(presentation?.comment == nil ? "Add Comment…" : "Edit Comment…", systemImage: "text.bubble") {
                store.activeSheet = .flowText(.comment(id))
            }
        }
        if store.isPlannedFlowInteraction(id) || isBranch {
            let presentation = design.presentation(of: id)
            let collapsed = (isBranch ? presentation?.secondaryCollapsed : presentation?.collapsed) == true
            let part = design.node(id)?.action != nil ? "Details" : "Branch"
            Button((collapsed ? "Expand " : "Collapse ") + part, systemImage: collapsed ? "chevron.right" : "chevron.down") {
                store.toggleFlowItemCollapsed(id)
            }
        }
        if store.canRemoveFlowItem(id) {
            Divider()
            if place?.event == nil {
                Button("Rename…", systemImage: "pencil") { store.activeSheet = .flowText(.rename(id)) }
            }
            Button("Delete", systemImage: "trash", role: .destructive) { store.removeFlowItem(id) }
        }
    }

    /// The tools for what is selected, over its card, or under it when there is no room.
    private func selectionBar(_ id: String, on screen: DomainUserFlow.Screen, beside card: CGRect, width: CGFloat) -> some View {
        let planned = store.isPlannedFlowInteraction(id)
        let isScreen = screen.id == id
        let isStart = store.flowDesign.startScreen == id
        let disabled = store.flowDesign.presentation(of: id)?.disabled == true
        let removable = store.canRemoveFlowItem(id)
        let count = 1 + (isScreen ? 2 : 0) + (planned ? 3 : 0) + (removable ? 1 : 0)
        let size = CGSize(width: CGFloat(count * 28 + 38), height: 30)
        let above = card.minY - size.height - 14 >= 2
        return HStack(spacing: 2) {
            barTool("Quick Add (A)", symbol: "plus", color: .purple) { store.activeSheet = .flowQuickAdd }
            if isScreen {
                barTool(isStart ? "Clear Start Screen" : "Set as Start Screen", symbol: isStart ? "flag.fill" : "flag") {
                    store.editFlow { $0.setStartScreen(isStart ? nil : id) }
                }
                barTool("Run in Simulator", symbol: "play") { store.openFlowSimulator() }
            }
            if planned {
                barTool("Duplicate (⌘D)", symbol: "plus.square.on.square") { store.duplicateFlowItem(id) }
                    .keyboardShortcut("d", modifiers: .command)
                barTool("Rename… (⌘R)", symbol: "pencil") { store.activeSheet = .flowText(.rename(id)) }
                    .keyboardShortcut("r", modifiers: .command)
                barTool(disabled ? "Enable (D)" : "Disable (D)", symbol: disabled ? "play.circle" : "pause.circle") {
                    store.toggleFlowItemDisabled(id)
                }
            }
            if removable {
                barTool("Delete", symbol: "trash", color: .red) { store.removeFlowItem(id) }
            }
            Menu {
                menu(for: id)
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .frame(width: 26, height: 24)
            .help("More")
            .accessibilityLabel("More")
        }
        .font(.system(size: 12))
        .frame(width: size.width, height: size.height)
        .background(store.studioPanelColor)
        .cornerRadius(8)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.35), lineWidth: 0.8))
        .shadow(radius: 3)
        .position(x: min(max(card.midX, size.width / 2 + 4), width - size.width / 2 - 4),
                  y: above ? card.minY - 14 - size.height / 2 : card.maxY + 10 + size.height / 2)
    }

    private func barTool(_ title: String, symbol: String, color: Color? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .foregroundStyle(color ?? (store.isDarkMode ? .white : .black))
                .frame(width: 26, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
    }

    nonisolated private static func draw(_ link: DomainUserFlow.Link, selected: Bool, zoom: CGFloat, offset: CGPoint,
                                         in context: inout GraphicsContext) {
        let start = CGPoint(x: link.source.x * zoom + offset.x, y: link.source.y * zoom + offset.y)
        let end = CGPoint(x: link.target.x * zoom + offset.x, y: link.target.y * zoom + offset.y)
        let color = Self.color(link.kind)
        var curve = Path()
        curve.move(to: start)
        var label = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
        if let height = link.overheadY {
            label.y = height * zoom + offset.y
            curve.addCurve(to: label, control1: CGPoint(x: start.x + 90 * zoom, y: start.y),
                           control2: CGPoint(x: start.x + 90 * zoom, y: label.y))
            curve.addCurve(to: end, control1: CGPoint(x: end.x - 90 * zoom, y: label.y),
                           control2: CGPoint(x: end.x - 90 * zoom, y: end.y))
        } else {
            let bend = max(26, (end.x - start.x) / 2)
            curve.addCurve(to: end, control1: CGPoint(x: start.x + bend, y: start.y),
                           control2: CGPoint(x: end.x - bend, y: end.y))
        }
        let dashed = link.kind == .back || link.kind == .planned || link.kind == .dismiss
        let selected = selected || link.isChosenStart
        context.stroke(curve, with: .color(color.opacity(selected ? 0.95 : 0.66)),
                       style: StrokeStyle(lineWidth: selected ? 2 : 1.1, dash: dashed ? [4, 3] : []))
        var arrow = Path()
        arrow.move(to: end)
        arrow.addLine(to: CGPoint(x: end.x - 6, y: end.y - 3))
        arrow.addLine(to: CGPoint(x: end.x - 6, y: end.y + 3))
        arrow.closeSubpath()
        context.fill(arrow, with: .color(color.opacity(0.88)))
        if let text = link.label {
            context.draw(Text(text).font(.system(size: max(7, 10 * zoom), weight: .medium, design: .monospaced))
                .foregroundColor(color), at: CGPoint(x: label.x, y: label.y - 7))
        }
    }

    nonisolated private static func color(_ kind: DomainUserFlow.Link.Kind) -> Color {
        switch kind {
        case .navigation: navigationColor
        case .action: .green
        case .back: .gray
        case .planned: plannedColor
        case .dismiss: .purple
        case .launch: .orange
        }
    }

    static func eventIcon(_ kind: String) -> String {
        switch kind {
        case "NavigationLink", "navigationDestination": "arrow.right.circle"
        case "sheet", "popover", "fullScreenCover": "macwindow"
        case "onAppear", "onDisappear", "task": "clock"
        case "onTimer": "timer"
        case "onDrag": "hand.draw"
        case "onScroll": "scroll"
        case "onChange", "onReceive", "refreshable", "onOpenURL": "arrow.triangle.2.circlepath"
        case "onSubmit", "onCommit": "return"
        default: "hand.tap"
        }
    }
}

/// How large the diagram is shown. It is a view of its own so that only it changes with each step of the zoom.
@MainActor
private struct ZoomLabel: View {
    let store: StudioWorkspaceStore
    var body: some View { Text("\(Int(72 * store.zoom))%").monospacedDigit().frame(minWidth: 34) }
}

/// Shows a drawing made for one zoom at the zoom there is now, by scaling it whole, and has it made again for that zoom
/// once it rests: to lay out every card at each step costs far more than to scale them.
@MainActor
private struct ZoomedDrawing<Drawing: View, Over: View>: View {
    let store: StudioWorkspaceStore
    @Binding var drawnZoom: Double
    /// The point that stays put as the drawing grows.
    let fixedPoint: CGPoint
    let drawnSize: CGSize
    let size: (Double) -> CGSize
    /// Kept as it is given: it is only drawn again when the view that makes it is.
    let drawing: Drawing
    let over: (Double) -> Over

    /// How much a drawing can be scaled before it shows.
    private static var limits: ClosedRange<Double> { 0.5...2 }
    private static var rest: Duration { .milliseconds(180) }

    init(store: StudioWorkspaceStore, drawnZoom: Binding<Double>, fixedPoint: CGPoint, drawnSize: CGSize,
         size: @escaping (Double) -> CGSize, @ViewBuilder drawing: () -> Drawing, @ViewBuilder over: @escaping (Double) -> Over) {
        self.store = store
        _drawnZoom = drawnZoom
        self.fixedPoint = fixedPoint
        self.drawnSize = drawnSize
        self.size = size
        self.drawing = drawing()
        self.over = over
    }

    var body: some View {
        let zoom = store.zoom, now = size(zoom)
        ZStack(alignment: .topLeading) {
            drawing
                .frame(width: drawnSize.width, height: drawnSize.height)
                .scaleEffect(zoom / drawnZoom, anchor: UnitPoint(x: fixedPoint.x / drawnSize.width, y: fixedPoint.y / drawnSize.height))
                .frame(width: now.width, height: now.height, alignment: .topLeading)
            over(zoom)
        }
        .frame(width: now.width, height: now.height, alignment: .topLeading)
        .task(id: zoom) {
            guard zoom != drawnZoom else { return }
            if Self.limits.contains(zoom / drawnZoom) {
                try? await Task.sleep(for: Self.rest)
                guard !Task.isCancelled else { return }
            }
            drawnZoom = zoom
        }
    }
}

/// What the library puts on the pasteboard for one of its items, so that no other text dropped is taken for one.
private enum FlowDragText {
    static let prefix = "graphviewstudio.flow:"
}

/// Takes the items of the library dropped on the diagram.
@MainActor
private struct FlowDropDelegate: DropDelegate {
    let store: StudioWorkspaceStore
    @Binding var hover: DomainUserFlow.DropTarget?
    /// A place of the diagram as a point of the flow.
    let point: (CGPoint) -> CGPoint

    private func target(_ info: DropInfo) -> DomainUserFlow.DropTarget? {
        guard let item = store.flowDraggedItem.flatMap(store.flowLibraryItem) else { return nil }
        return store.userFlow.dropTarget(for: item, at: point(info.location))
    }

    func validateDrop(info: DropInfo) -> Bool { store.flowDraggedItem != nil }

    func dropEntered(info: DropInfo) { hover = target(info) }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        let target = target(info)
        if target != hover { hover = target }
        return DropProposal(operation: target == nil ? .forbidden : .copy)
    }

    func dropExited(info: DropInfo) { hover = nil }

    func performDrop(info: DropInfo) -> Bool {
        hover = nil
        guard target(info) != nil, let id = store.flowDraggedItem,
              let provider = info.itemProviders(for: [.text]).first else { return false }
        let place = point(info.location)
        store.flowDraggedItem = nil
        _ = provider.loadObject(ofClass: NSString.self) { [store] text, _ in
            let dropped = text as? String
            Task { @MainActor in
                // A drag from the library that ended elsewhere leaves its item behind: another text is not it.
                if dropped == FlowDragText.prefix + id { store.dropFlowLibraryItem(id, at: place) }
            }
        }
        return true
    }
}

@MainActor
struct FlowWorkspaceLibrary: View {
    @Bindable var store: StudioWorkspaceStore
    @State private var tab: FlowLibraryTab = .all
    @State private var query = ""
    @State private var collapsed: Set<String> = []
    @State private var lastAdded: (id: String, time: Date)?

    var body: some View {
        let sections = DomainFlowLibrarySection.sections(tab: tab, query: query, collapsed: collapsed, prefabs: store.flowPrefabs)
        VStack(alignment: .leading, spacing: 9) {
            Text("Library").font(.headline)
            Text(store.flowLibraryError ?? "Drag to the diagram, or click to add to what is selected.")
                .font(.caption2).foregroundStyle(.secondary).lineLimit(3)
            Picker("Library category", selection: $tab) {
                ForEach(FlowLibraryTab.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            TextField("Search button, sheet, list…", text: $query).textFieldStyle(.roundedBorder)
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                        if tab == .all && (index == 0 || sections[index - 1].category != section.category) {
                            Text(section.category.title).font(.caption).fontWeight(.semibold).padding(.top, 3)
                        }
                        Button {
                            if collapsed.contains(section.id) { collapsed.remove(section.id) }
                            else { collapsed.insert(section.id) }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: collapsed.contains(section.id) ? "chevron.right" : "chevron.down")
                                Text(section.title).fontWeight(.semibold)
                                Text(String(section.count)).foregroundStyle(.secondary)
                            }
                            .font(.caption)
                        }
                        .buttonStyle(.plain)
                        if !section.items.isEmpty {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 95), spacing: 5)], alignment: .leading, spacing: 5) {
                                ForEach(section.items) { item in
                                    chip(item, in: section.category)
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(12)
        .background(store.studioPanelColor)
        .cornerRadius(8)
        .padding(6)
        .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 320)
    }

    private func chip(_ item: DomainFlowLibrarySection.Item, in category: FlowLibraryTab) -> some View {
        HStack(spacing: 4) {
            Image(systemName: item.symbol).foregroundStyle(category == .screens ? FlowCanvasView.navigationColor : .green).fixedSize()
            Text(item.title).lineLimit(1)
        }
        .font(.caption2)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(Color.gray.opacity(0.10))
        .cornerRadius(6)
        .contentShape(Rectangle())
        .onTapGesture { add(item, in: category) }
        .onDrag {
            store.flowDraggedItem = item.id
            return NSItemProvider(object: (FlowDragText.prefix + item.id) as NSString)
        }
        .help(item.title)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .contextMenu {
            if let prefab = store.flowLibraryItem(item.id)?.prefab {
                Button("Rename…", systemImage: "pencil") { store.activeSheet = .flowText(.renamePrefab(prefab.id)) }
                Button("Delete…", systemImage: "trash", role: .destructive) { store.flowPrefabPendingDeletion = prefab.name }
            }
        }
    }

    /// Adds an item once, though the click is a double one.
    private func add(_ item: DomainFlowLibrarySection.Item, in category: FlowLibraryTab) {
        let now = Date()
        if let lastAdded, lastAdded.id == item.id, now.timeIntervalSince(lastAdded.time) < 0.4 { return }
        lastAdded = (item.id, now)
        store.addFlowLibraryItem(item.id, category: category)
    }
}
