import Foundation
import CoreGraphics

/// The source-backed user flow and its planned additions, placed in the original screen columns or where the user left
/// each card.
public struct DomainUserFlow: Sendable {
    public struct Screen: Identifiable, Sendable {
        public let id: String
        public let name: String
        public let module: String?
        public let isPlanned: Bool
        public fileprivate(set) var frame: CGRect
        public fileprivate(set) var events: [Event]
    }

    public struct Event: Identifiable, Sendable {
        public let id: String
        public let title: String
        public let kind: String
        public fileprivate(set) var frame: CGRect
        public let canExpand: Bool
        public let showsSource: Bool
        public let isPlanned: Bool
        public let isDisabled: Bool
        public let isCollapsed: Bool
        public let comment: String?
        /// Whether the code leads from it to a screen.
        public let leads: Bool
        /// Whether it shows its screen itself, as a `NavigationLink` or a `.sheet` does.
        public let navigates: Bool
        public fileprivate(set) var steps: [Step]
    }

    public struct Step: Identifiable, Sendable {
        /// How a step reads: something that runs, a decision or a wait of the code, or a planned block with steps.
        public enum Style: Sendable { case action, condition, block }

        public let id: String
        public let title: String
        public let symbol: String
        public fileprivate(set) var frame: CGRect
        public let style: Style
        public let isPlanned: Bool
        /// The row of an Else or On Complete branch, which is part of the step that holds it.
        public let isBranch: Bool
        public let isDisabled: Bool
        public let isCollapsed: Bool
        public let comment: String?
        /// Whether it opens a screen, so a link can be drawn from it.
        public let takesTarget: Bool
        public let hasTarget: Bool
        let depth: Int
    }

    public struct Link: Identifiable, Sendable {
        public enum Kind: String, CaseIterable, Sendable {
            case navigation = "Navigation", action = "Action", back = "Back", planned = "Planned", dismiss = "Dismiss"
            case launch = "App start"
        }

        enum Route: Sendable { case direct, back, skip, start }

        public let id: Int
        public let kind: Kind
        public fileprivate(set) var source: CGPoint
        public fileprivate(set) var target: CGPoint
        public fileprivate(set) var overheadY: CGFloat?
        public let label: String?
        public let event: String?
        /// The screen it leaves; `nil` for the app's start.
        public let from: String?
        public let to: String
        /// The planned step it comes from.
        public let step: String?
        /// Whether it leads the app's start to the screen the design chose.
        public let isChosenStart: Bool
        let route: Route

        /// Whether it leaves, arrives at or comes from what is selected.
        public func touches(_ id: String?) -> Bool {
            guard let id else { return false }
            return id == event || id == from || id == to || id == step
        }
    }

    /// Where something of the library would go.
    public enum DropTarget: Equatable, Sendable {
        /// The top-left corner of a new screen.
        case canvas(CGPoint)
        case screen(String)
        case event(String)
        /// Inside the branch this row opens.
        case step(String)

        public var id: String? {
            switch self {
            case .canvas: nil
            case .screen(let id), .event(let id), .step(let id): id
            }
        }
    }

    /// A screen, a trigger of it or a step of the trigger, with what holds it.
    public struct Place: Equatable, Sendable {
        public let screen: String
        public var event: String?
        public var step: String?
    }

    public private(set) var screens: [Screen]
    public private(set) var links: [Link]
    public let launchFrame: CGRect?
    /// From ``origin`` to the far edge of the cards, with a margin.
    public private(set) var size: CGSize
    /// The top-left corner of what is drawn: zero, or before it when a card was moved past the edges.
    public private(set) var origin: CGPoint = .zero
    /// The screen the design chose as where the app starts.
    public let startScreen: String?
    private let baseSize: CGSize

    /// How far past the top and left edges a card may go.
    static let reach: CGFloat = 1_000

    init(flow: UserFlow, design: FlowDesign = FlowDesign(), hidingSourceOf hidden: Set<String>,
         positions: [String: CGPoint] = [:]) {
        let layout = UserFlowLayout.layout(flow, hidingSourceOf: hidden)
        baseSize = layout.size
        size = layout.size
        launchFrame = layout.launch
        startScreen = flow.startScreen
        let leading = Set(flow.transitions.filter { $0.link == nil }.map(\.event))
        let names = Dictionary(flow.screens.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let collapsedBranches = Set(design.nodes.filter { $0.presentation?.secondaryCollapsed == true }.map(\.id))
        screens = flow.screens.compactMap { screen in
            guard let frame = layout.cards[screen.id] else { return nil }
            let events = screen.events.compactMap { event -> Event? in
                guard let row = layout.events[event.id] else { return nil }
                let source = hidden.contains(event.id) ? event.visiblePlannedSteps : event.displayedSteps
                let steps = source.compactMap { step -> Step? in
                    guard let frame = layout.steps[step.id] else { return nil }
                    let owner = step.isBranch ? FlowDesign.owner(ofBranch: step.id)?.id : nil
                    return Step(id: step.id, title: step.text(screenName: { names[$0] }, functions: flow.functions, compact: true),
                                symbol: step.symbol, frame: frame, style: step.style, isPlanned: step.isPlanned,
                                isBranch: step.isBranch, isDisabled: step.isDisabled,
                                isCollapsed: owner.map(collapsedBranches.contains) ?? (step.presentation?.collapsed == true),
                                comment: step.presentation?.comment, takesTarget: step.action?.kind.takesTarget == true,
                                hasTarget: step.action?.target.map { names[$0] != nil } ?? false, depth: step.depth)
                }
                return Event(id: event.id, title: event.title, kind: event.kind, frame: row,
                             canExpand: !event.sourceSteps.isEmpty, showsSource: !hidden.contains(event.id),
                             isPlanned: event.isPlanned, isDisabled: event.presentation?.disabled == true,
                             isCollapsed: event.presentation?.collapsed == true, comment: event.presentation?.comment,
                             leads: leading.contains(event.id), navigates: SwiftDeclaration.navigationEvents.contains(event.kind),
                             steps: steps)
            }
            return Screen(id: screen.id, name: screen.name, module: screen.module, isPlanned: screen.isPlanned, frame: frame, events: events)
        }
        let transitions = flow.transitions.enumerated().compactMap { index, transition -> Link? in
            guard let row = transition.link.flatMap({ layout.steps[$0] }) ?? layout.events[transition.event],
                  let from = layout.cards[transition.from], let to = layout.cards[transition.to] else { return nil }
            let skips = (flow.layers[transition.to] ?? 0) - (flow.layers[transition.from] ?? 0) > 1
            let kind: Link.Kind = transition.isDismiss ? .dismiss : transition.link != nil ? .planned
                : transition.isBack ? .back : transition.isNavigation ? .navigation : .action
            return Link(id: index, kind: kind, source: CGPoint(x: from.maxX, y: row.midY),
                        target: CGPoint(x: to.minX, y: to.minY + 26), overheadY: nil,
                        label: transition.label ?? (transition.isBack ? nil : transition.via.last.map { "via " + $0 }),
                        event: transition.event, from: transition.from, to: transition.to, step: transition.link,
                        isChosenStart: false, route: transition.isBack ? .back : skips ? .skip : .direct)
        }
        // The app's own starts, and a planned one to the screen the design chose when none of them reaches it.
        var launches = flow.launches.map { (to: $0.to, via: $0.via.last.map { "via " + $0 }, kind: Link.Kind.launch) }
        if let start = flow.startScreen, !launches.contains(where: { $0.to == start }) { launches.append((start, nil, .planned)) }
        let starts = launches.enumerated().compactMap { index, launch -> Link? in
            guard let from = layout.launch, let to = layout.cards[launch.to] else { return nil }
            let chosen = launch.to == flow.startScreen
            let label = [chosen ? "start" : nil, launch.via].compactMap { $0 }.joined(separator: " · ")
            return Link(id: flow.transitions.count + index, kind: launch.kind, source: CGPoint(x: from.maxX, y: from.midY),
                        target: CGPoint(x: to.minX, y: to.minY + 26), overheadY: nil, label: label.isEmpty ? nil : label,
                        event: nil, from: nil, to: launch.to, step: nil, isChosenStart: chosen,
                        route: (flow.layers[launch.to] ?? 0) > 0 ? .start : .direct)
        }
        links = starts + transitions
        for index in screens.indices {
            guard let place = positions[screens[index].id] else { continue }
            shift(index, by: CGSize(width: Self.kept(place).x - screens[index].frame.minX,
                                    height: Self.kept(place).y - screens[index].frame.minY))
        }
        route()
        measure()
    }

    // MARK: Moving cards

    /// The flow with one card moved. ``origin`` stays, so that nothing else moves under the pointer of a drag.
    public func moving(_ screen: String, by offset: CGSize) -> DomainUserFlow {
        guard let index = screens.firstIndex(where: { $0.id == screen }) else { return self }
        var moved = self
        let from = screens[index].frame.origin
        let to = Self.kept(CGPoint(x: from.x + offset.width, y: from.y + offset.height))
        moved.shift(index, by: CGSize(width: to.x - from.x, height: to.y - from.y))
        moved.route()
        moved.measure(keepingOrigin: true)
        return moved
    }

    private static func kept(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(max(point.x, -reach), 100_000), y: min(max(point.y, -reach), 100_000))
    }

    /// Moves a card with its rows and the ends of its links.
    private mutating func shift(_ index: Int, by offset: CGSize) {
        guard offset != .zero else { return }
        let id = screens[index].id
        screens[index].frame = screens[index].frame.offsetBy(dx: offset.width, dy: offset.height)
        for event in screens[index].events.indices {
            screens[index].events[event].frame = screens[index].events[event].frame.offsetBy(dx: offset.width, dy: offset.height)
            for step in screens[index].events[event].steps.indices {
                let frame = screens[index].events[event].steps[step].frame
                screens[index].events[event].steps[step].frame = frame.offsetBy(dx: offset.width, dy: offset.height)
            }
        }
        for link in links.indices {
            if links[link].from == id {
                links[link].source = CGPoint(x: links[link].source.x + offset.width, y: links[link].source.y + offset.height)
            }
            if links[link].to == id {
                links[link].target = CGPoint(x: links[link].target.x + offset.width, y: links[link].target.y + offset.height)
            }
        }
    }

    /// Finds how high the links that go over the cards run.
    private mutating func route() {
        let tops = Dictionary(screens.map { ($0.id, $0.frame.minY) }, uniquingKeysWith: { first, _ in first })
        let top = tops.values.min() ?? 0
        for index in links.indices {
            let link = links[index]
            links[index].overheadY = switch link.route {
            case .direct: nil
            case .back: min(link.from.flatMap { tops[$0] } ?? top, tops[link.to] ?? top) - 24
            case .skip: top - 12
            case .start: top - 30
            }
        }
    }

    private mutating func measure(keepingOrigin: Bool = false) {
        let margin = UserFlowLayout.margin
        if !keepingOrigin {
            let left = screens.map(\.frame.minX).min() ?? 0
            let top = min(screens.map(\.frame.minY).min() ?? 0, links.compactMap(\.overheadY).min() ?? 0)
            origin = CGPoint(x: left < 0 ? left - margin : 0, y: top < 0 ? top - margin : 0)
        }
        let right = max(baseSize.width, (screens.map(\.frame.maxX).max() ?? 0) + margin)
        let bottom = max(baseSize.height, (screens.map(\.frame.maxY).max() ?? 0) + margin)
        size = CGSize(width: right - origin.x, height: bottom - origin.y)
    }

    /// A top-left corner for a new card of `size`, near `start`: moved down, then right, until it covers no card but
    /// `ignored`; past the last card when nothing near is free.
    public func freeOrigin(for size: CGSize, near start: CGPoint, ignoring ignored: String? = nil) -> CGPoint {
        let gap = UserFlowLayout.rowGap
        let cards = screens.filter { $0.id != ignored }.map(\.frame)
        for column in 0..<6 {
            for row in 0..<16 {
                let place = CGPoint(x: start.x + CGFloat(column) * (size.width + gap), y: start.y + CGFloat(row) * 40)
                let frame = CGRect(origin: place, size: size).insetBy(dx: -gap / 2, dy: -gap / 2)
                if !cards.contains(where: { $0.intersects(frame) }) { return place }
            }
        }
        return CGPoint(x: (cards.map(\.maxX).max() ?? 0) + UserFlowLayout.columnGap / 2, y: start.y)
    }

    // MARK: What is where

    public func place(of id: String) -> Place? {
        for screen in screens {
            if screen.id == id { return Place(screen: id) }
            for event in screen.events {
                if event.id == id { return Place(screen: screen.id, event: id) }
                if event.steps.contains(where: { $0.id == id }) { return Place(screen: screen.id, event: event.id, step: id) }
            }
        }
        return nil
    }

    public func screen(at point: CGPoint) -> Screen? { screens.last { $0.frame.contains(point) } }

    /// The step, the trigger or, failing those, the screen under a point. The space left of an indented row is its own.
    public func item(at point: CGPoint) -> String? {
        guard let screen = screen(at: point) else { return nil }
        for event in screen.events {
            if event.frame.minY <= point.y, point.y < event.frame.maxY { return event.id }
            if let step = event.steps.first(where: { $0.frame.minY <= point.y && point.y < $0.frame.maxY }) { return step.id }
        }
        return screen.id
    }

    /// Where the links of a trigger, or of a planned step that opens a screen, leave its card.
    public func port(of id: String) -> CGPoint? {
        for screen in screens {
            for event in screen.events {
                if event.id == id { return CGPoint(x: screen.frame.maxX, y: event.frame.midY) }
                if let step = event.steps.first(where: { $0.id == id }) {
                    return step.takesTarget ? CGPoint(x: screen.frame.maxX, y: step.frame.midY) : nil
                }
            }
        }
        return nil
    }

    /// The nearest port within `reach` of a point.
    public func port(near point: CGPoint, reach: CGFloat) -> String? {
        var best: (id: String, distance: CGFloat)?
        for screen in screens where abs(screen.frame.maxX - point.x) <= reach {
            for event in screen.events {
                let rows = [(event.id, event.frame.midY)] + event.steps.filter(\.takesTarget).map { ($0.id, $0.frame.midY) }
                for (id, y) in rows where abs(y - point.y) <= reach && abs(y - point.y) < (best?.distance ?? .infinity) {
                    best = (id, abs(y - point.y))
                }
            }
        }
        return best?.id
    }

    /// Where `item` would go if dropped at a point: a template anywhere; a trigger on the planned trigger under it,
    /// which takes its kind, else on the screen; a step in the branch or the trigger under it, else on the screen.
    /// `nil` where it would go nowhere, such as a step over empty canvas.
    public func dropTarget(for item: FlowLibraryItem, at point: CGPoint) -> DropTarget? {
        if item.screenTemplate != nil { return .canvas(Self.kept(point)) }
        guard let id = self.item(at: point), let place = place(of: id) else { return nil }
        guard let event = place.event, item.prefab == nil else { return .screen(place.screen) }
        if item.stepContent != nil {
            return place.step.flatMap(branchRow(of:)).map { .step($0) } ?? .event(event)
        }
        return FlowDesign.isPlanned(event) ? .event(event) : .screen(place.screen)
    }

    /// The row whose branch a step dropped on `id` joins: a block's or a branch's own; for an action, the one it is
    /// indented under; `nil` at the top of the trigger's steps.
    func branchRow(of id: String) -> String? {
        guard let place = place(of: id), place.step != nil,
              let steps = screens.first(where: { $0.id == place.screen })?.events.first(where: { $0.id == place.event })?.steps,
              let index = steps.firstIndex(where: { $0.id == id }), steps[index].isPlanned else { return nil }
        if steps[index].style != .action { return id }
        guard steps[index].depth > 0 else { return nil }
        return steps[..<index].last { $0.isPlanned && $0.depth == steps[index].depth - 1 }?.id
    }

    /// `3 screens · 2 transitions · 4 planned · starts at Home`.
    public var summary: String {
        func counted(_ count: Int, _ noun: String) -> String { "\(count) \(noun)\(count == 1 ? "" : "s")" }
        let ways = links.filter { $0.from != nil }
        let events = screens.flatMap(\.events)
        let planned = screens.filter(\.isPlanned).count + ways.filter { $0.step != nil }.count + events.filter(\.isPlanned).count
        return [counted(screens.count, "screen"), counted(ways.count, "transition"), planned == 0 ? nil : "\(planned) planned",
                screens.first { $0.id == startScreen }.map { "starts at " + $0.name }].compactMap { $0 }.joined(separator: " · ")
    }
}

extension UserFlow.Step {
    var symbol: String {
        switch kind {
        case .action(let action): action.kind.symbol
        case .condition: FlowLogic.condition.symbol
        case .otherwise, .onComplete: "arrow.turn.down.right"
        case .delay: FlowLogic.delay.symbol
        case .loop: FlowLogic.loop.symbol
        case .animate: FlowLogic.animate.symbol
        case .source(let kind, _): kind.symbol
        }
    }

    var style: DomainUserFlow.Step.Style {
        switch kind {
        case .action, .source(.action, _): .action
        case .condition, .otherwise, .source: .condition
        case .delay, .loop, .animate, .onComplete: .block
        }
    }
}

public struct DomainFlowLibrarySection: Identifiable, Sendable {
    public struct Item: Identifiable, Sendable {
        public let id: String
        public let title: String
        public let symbol: String
    }

    public let id: String
    public let title: String
    public let category: FlowLibraryTab
    public let count: Int
    public let items: [Item]

    public static func sections(tab: FlowLibraryTab, query: String, collapsed: Set<String>,
                                 prefabs: [FlowPrefab] = [], offering offered: (FlowLibraryItem) -> Bool = { _ in true }) -> [Self] {
        FlowLibrary.sections(tab: tab, query: query, collapsed: collapsed, prefabs: prefabs).compactMap { section in
            let items = section.items.filter(offered)
            guard section.items.isEmpty || !items.isEmpty else { return nil }
            return Self(id: section.group.id, title: section.group.title, category: section.group.tab,
                        count: section.items.isEmpty ? section.count : items.count,
                        items: items.map { Item(id: $0.id, title: $0.title, symbol: $0.symbol) })
        }
    }
}
