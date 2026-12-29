import Foundation

/// A reusable screen or trigger. Chains stay flat and targets use screen names or portable function signatures.
public struct FlowPrefab: Codable, Equatable, Sendable {
    public struct Node: Codable, Equatable, Sendable {
        public let id: String
        public let parent: String?
        public let branch: FlowDesign.Branch
        public let content: FlowDesign.Node.Content
        public var call: FlowCallSettings?
        public var delayExpression: String?
        public var presentation: FlowInteractionPresentation?
    }

    public struct Event: Codable, Equatable, Sendable {
        public let title: String
        public let kind: String
        public let nodes: [Node]
        public var input: FlowTriggerSettings?
        public var presentation: FlowInteractionPresentation?
    }

    public let id: String
    public var name: String
    /// Present for a screen prefab; absent for a trigger prefab.
    public let screenName: String?
    public let events: [Event]

    /// Captures planned triggers of a screen, or one selected trigger with its planned chain, without recursion.
    static func capture(_ id: String, named name: String, flow: UserFlow, design: FlowDesign) -> FlowPrefab? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        let screen = flow.screen(id)
        let chosen: [UserFlow.Event]
        if let screen {
            chosen = screen.events.filter(\.isPlanned)
        } else if let event = flow.event(id) {
            chosen = [event]
        } else {
            return nil
        }
        let names = Dictionary(flow.screens.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let chains = Dictionary(grouping: design.nodes, by: \.event)
        let events = chosen.map { event in
            Event(title: event.title, kind: event.kind, nodes: (chains[event.id] ?? []).map { node in
                var content = node.content
                if case .callFunction(let function)? = node.action {
                    content = .action(.callFunction(function: function?.portable))
                } else if let action = node.action {
                    content = .action(action.withTarget(action.target.flatMap { names[$0] }))
                }
                return Node(id: node.id, parent: node.parent, branch: node.branch, content: content, call: node.call, delayExpression: node.delayExpression, presentation: node.presentation)
            }, input: design.events.first { $0.id == event.id }?.input, presentation: design.presentation(of: event.id))
        }
        return FlowPrefab(id: UUID().uuidString, name: name, screenName: screen?.name, events: events)
    }

    /// The prefab as the library lists it, `prefab.<id>`.
    public var libraryItem: FlowLibraryItem {
        let content: FlowLibraryItem.Content
        if let screenName {
            content = .screen(FlowScreenTemplate(name: screenName, events: events.map { FlowEventTemplate($0.title, $0.kind) }))
        } else {
            content = .event(events.first?.kind ?? "Button")
        }
        return FlowLibraryItem(id: "prefab." + id, title: name, symbol: "shippingbox", keywords: ["prefab"], content: content, prefab: self)
    }
}

extension FlowDesign {
    /// Inserts an independent copy in two flat passes. Screen names resolve in flow order; function signatures must
    /// match a unique declaration in the receiving map.
    @discardableResult
    mutating func insertPrefab(_ prefab: FlowPrefab, on host: String? = nil, screens current: [UserFlow.Screen],
                               functions: FlowFunctionCatalog = .init()) -> String? {
        let screen: String
        if let name = prefab.screenName {
            screen = addScreen(named: name, avoiding: Set(current.map(\.name)))
        } else {
            guard let host, current.contains(where: { $0.id == host }), !prefab.events.isEmpty else { return nil }
            screen = host
        }
        let targets = Dictionary(current.map { ($0.name, $0.id) }, uniquingKeysWith: { first, _ in first })
        var firstEvent: String?
        for event in prefab.events {
            let newEvent = addEvent(to: screen, title: event.title, kind: event.kind)
            events[events.count - 1].presentation = event.presentation
            events[events.count - 1].input = event.input
            if firstEvent == nil { firstEvent = newEvent }
            var ids: [String: String] = [:]
            for node in event.nodes { ids[node.id] = Self.newID("node") }
            for node in event.nodes {
                var content = node.content
                if case .action(.callFunction(let function)) = content {
                    let portable = function?.portable
                    let matched = portable.flatMap { functions.resolve($0).choice?.reference }
                    content = .action(.callFunction(function: matched ?? portable))
                } else if case .action(let action) = content {
                    content = .action(action.withTarget(action.target.flatMap { targets[$0] }))
                }
                nodes.append(FlowDesign.Node(id: ids[node.id]!, event: newEvent, parent: node.parent.flatMap { ids[$0] },
                                             branch: node.branch, content: content, call: node.call, delayExpression: node.delayExpression, presentation: node.presentation))
            }
        }
        return prefab.screenName == nil ? firstEvent : screen
    }
}
