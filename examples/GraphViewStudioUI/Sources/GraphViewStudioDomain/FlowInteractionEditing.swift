import Foundation

/// Editor presentation and execution controls shared by planned steps and triggers.
public struct FlowInteractionPresentation: Codable, Equatable, Sendable {
    public var name: String?
    public var comment: String?
    public var disabled: Bool?
    public var collapsed: Bool?
    public var secondaryCollapsed: Bool?

    public init(name: String? = nil, comment: String? = nil, disabled: Bool? = nil, collapsed: Bool? = nil,
                secondaryCollapsed: Bool? = nil) {
        self.name = name
        self.comment = comment
        self.disabled = disabled
        self.collapsed = collapsed
        self.secondaryCollapsed = secondaryCollapsed
    }
}

extension FlowDesign {
    public func presentation(of id: String) -> FlowInteractionPresentation? {
        let owner = Self.owner(ofBranch: id)?.id ?? id
        return node(owner)?.presentation ?? events.first(where: { $0.id == owner })?.presentation
    }

    public mutating func updatePresentation(_ id: String, _ update: (inout FlowInteractionPresentation) -> Void) {
        if let index = nodes.firstIndex(where: { $0.id == id }) {
            var value = nodes[index].presentation ?? .init()
            update(&value)
            nodes[index].presentation = value == .init() ? nil : value
        } else if let index = events.firstIndex(where: { $0.id == id }) {
            var value = events[index].presentation ?? .init()
            update(&value)
            events[index].presentation = value == .init() ? nil : value
        }
    }

    public mutating func setComment(_ id: String, _ comment: String) {
        let text = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        updatePresentation(id) { $0.comment = text.isEmpty ? nil : text }
    }

    public mutating func toggleDisabled(_ id: String) {
        updatePresentation(id) { $0.disabled = $0.disabled == true ? nil : true }
    }

    public mutating func toggleCollapsed(_ id: String) {
        if let owner = Self.owner(ofBranch: id), node(owner.id)?.content.secondaryBranch == owner.branch {
            updatePresentation(owner.id) { $0.secondaryCollapsed = $0.secondaryCollapsed == true ? nil : true }
        } else {
            updatePresentation(id) { $0.collapsed = $0.collapsed == true ? nil : true }
        }
    }

    /// Duplicate one trigger or a step subtree, keeping the order within each list.
    public mutating func duplicate(_ id: String) -> String? {
        if let original = events.first(where: { $0.id == id }) {
            let copiedID = addEvent(to: original.screen, title: original.title, kind: original.kind)
            events[events.count - 1].presentation = original.presentation
            events[events.count - 1].input = original.input
            let originals = nodes.filter { $0.event == id }
            nodes.append(contentsOf: Self.copy(originals, to: copiedID).nodes)
            return copiedID
        }
        guard let index = nodes.firstIndex(where: { $0.id == id }) else { return nil }
        let root = nodes[index]
        let chain = nodes.filter { $0.event == root.event }
        let children = Dictionary(grouping: chain, by: \.parent)
        var pending = [id]
        var visited: Set<String> = []
        while let current = pending.popLast() {
            guard visited.insert(current).inserted else { continue }
            pending.append(contentsOf: (children[current] ?? []).map(\.id).filter { !visited.contains($0) })
        }
        let copy = Self.copy(chain.filter { visited.contains($0.id) }, to: root.event, keepingExternalParents: true)
        nodes.insert(contentsOf: copy.nodes, at: index + 1)
        return copy.ids[id]
    }

    private static func copy(_ originals: [Node], to event: String, keepingExternalParents: Bool = false)
        -> (nodes: [Node], ids: [String: String]) {
        let ids = Dictionary(originals.map { ($0.id, newID("node")) }, uniquingKeysWith: { first, _ in first })
        let copies = originals.compactMap { node -> Node? in
            guard let id = ids[node.id] else { return nil }
            let parent = node.parent.flatMap { ids[$0] ?? (keepingExternalParents ? $0 : nil) }
            return Node(id: id, event: event, parent: parent, branch: node.branch, content: node.content,
                        call: node.call, delayExpression: node.delayExpression, presentation: node.presentation)
        }
        return (copies, ids)
    }
}

