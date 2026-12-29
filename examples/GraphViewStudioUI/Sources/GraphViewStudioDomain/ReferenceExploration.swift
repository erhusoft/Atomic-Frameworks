import Foundation
import CoreGraphics

public enum MemoryRetentionRole: String, CaseIterable, Sendable {
    case owner, held, shared, cycle
}

public enum MemoryReferenceStrength: String, Hashable, Sendable {
    case strong, weak, unowned, unspecified

    init(edge: ProjectMap.Edge) {
        // Containment and calls describe structure, not ARC ownership. Hand-authored links
        // can state ownership using their type or label.
        guard edge.kind == .connection else { self = .unspecified; return }
        let words = [edge.type, edge.label].compactMap { $0 }.flatMap {
            $0.lowercased().split { !$0.isLetter }
        }
        if words.contains("weak") { self = .weak }
        else if words.contains("unowned") { self = .unowned }
        else if words.contains(where: { ["strong", "owns", "retains", "owner", "ownership"].contains($0) }) {
            self = .strong
        } else { self = .unspecified }
    }
}

public struct MemoryGraphReference: Hashable, Sendable {
    public let from: String
    public let to: String
    public let label: String
    public let strength: MemoryReferenceStrength
}

public struct MemoryGraphCard: Identifiable, Sendable {
    public var id: String { node.id }
    public let node: DomainNodeSummary
    public let role: MemoryRetentionRole
    public let incoming: Int
    public let outgoing: Int
    public let reachesFocus: Bool
    public let reachedFromFocus: Bool
}

public struct MemoryGraphColumn: Identifiable, Sendable {
    public var id: Int { distance }
    public let distance: Int
    public let cards: [MemoryGraphCard]
    public let overflow: Int
}

public struct MemoryGraphLayout: Sendable {
    public let columns: [MemoryGraphColumn]
    public let references: [MemoryGraphReference]
    private let cycles: [String: Int]

    init(columns: [MemoryGraphColumn] = [], references: [MemoryGraphReference] = [], cycles: [String: Int] = [:]) {
        self.columns = columns
        self.references = references
        self.cycles = cycles
    }

    public func isCycle(_ reference: MemoryGraphReference) -> Bool {
        reference.strength == .strong && cycles[reference.from].map { $0 == cycles[reference.to] } == true
    }
}

public enum CallMapDirection: Hashable, Sendable {
    case callers, callees
}

public struct CallMapBranch: Identifiable, Sendable {
    public var id: [String] { path }
    public let node: DomainNodeSummary
    public let path: [String]
    public let repeated: Bool
    public let hasChildren: Bool
}

public struct DomainReferenceExplorer: Sendable {
    public let nodes: [DomainNodeSummary]
    public let navigatorNodes: [DomainNodeSummary]
    public let modulesBySize: [(name: String, count: Int)]
    private let byID: [String: DomainNodeSummary]
    private let incoming: [String: [MemoryGraphReference]]
    private let outgoing: [String: [MemoryGraphReference]]
    private let callers: [String: [String]]
    private let callees: [String: [String]]
    private let cycles: [String: Int]

    init(nodes: [DomainNodeSummary], map: ProjectMap, files: [String: String]) {
        self.nodes = nodes
        navigatorNodes = nodes.filter { !ProjectGraphDisplay.detailTypes.contains($0.typeID) }
        let groups = Dictionary(grouping: navigatorNodes, by: \.moduleName)
        modulesBySize = groups.map { (name: $0.key, count: $0.value.count) }.sorted {
            $0.count == $1.count ? $0.name < $1.name : $0.count > $1.count
        }
        byID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) })
        var references: Set<MemoryGraphReference> = []
        var next: [String: Set<String>] = [:]
        var previous: [String: Set<String>] = [:]
        func call(_ from: String, _ to: String) {
            next[from, default: []].insert(to)
            previous[to, default: []].insert(from)
        }
        for edge in map.edges {
            let label = edge.label ?? map.linkType(of: edge)
            references.insert(MemoryGraphReference(from: edge.from, to: edge.to, label: label,
                                                    strength: MemoryReferenceStrength(edge: edge)))
            guard edge.kind != .contains else { continue }
            call(edge.from, edge.to)
            if let source = byID[edge.from], let target = byID[edge.to],
               let fromFile = files[source.filePath], let toFile = files[target.filePath], fromFile != toFile {
                call(fromFile, toFile)
            }
        }
        let ordered = references.sorted { ($0.from, $0.to, $0.label, $0.strength.rawValue) < ($1.from, $1.to, $1.label, $1.strength.rawValue) }
        incoming = Dictionary(grouping: ordered, by: \.to)
        outgoing = Dictionary(grouping: ordered, by: \.from)
        let titles = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0.title) })
        func orderedIDs(_ ids: Set<String>) -> [String] {
            ids.sorted { (titles[$0] ?? $0, $0) < (titles[$1] ?? $1, $1) }
        }
        callers = previous.mapValues(orderedIDs)
        callees = next.mapValues(orderedIDs)
        cycles = Self.strongCycles(ordered)
    }

    public func node(_ id: String) -> DomainNodeSummary? { byID[id] }

    public func references(toOrFrom id: String, direction: CallMapDirection) -> [MemoryGraphReference] {
        direction == .callers ? incoming[id, default: []] : outgoing[id, default: []]
    }

    public func search(_ query: String, limit: Int = 30) -> [DomainNodeSummary] {
        let words = query.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return [] }
        return Array(nodes.lazy.filter { node in
            words.allSatisfy { term in
                [node.title, node.subtitle, node.filePath, node.moduleName].contains { $0.localizedCaseInsensitiveContains(term) }
            }
        }.prefix(max(0, limit)))
    }

    public func branches(from path: [String], direction: CallMapDirection) -> [CallMapBranch] {
        guard let parent = path.last else { return [] }
        let index = direction == .callers ? callers : callees
        let ancestors = Set(path)
        return index[parent, default: []].compactMap { id in
            guard let node = byID[id] else { return nil }
            let repeated = ancestors.contains(id)
            return CallMapBranch(node: node, path: path + [id], repeated: repeated,
                                 hasChildren: !repeated && !index[id, default: []].isEmpty)
        }
    }

    public func memory(focus: String, depth: Int = 1, columnLimit: Int = 12,
                       hiddenModules: Set<String> = []) -> MemoryGraphLayout {
        guard byID[focus] != nil else { return MemoryGraphLayout() }
        func distances(_ index: [String: [MemoryGraphReference]], next: KeyPath<MemoryGraphReference, String>) -> [String: Int] {
            var distances = [focus: 0]
            var queue = [focus]
            var cursor = 0
            while cursor < queue.count {
                let id = queue[cursor]
                cursor += 1
                let distance = distances[id, default: 0]
                guard distance < depth else { continue }
                for edge in index[id, default: []] {
                    let neighbor = edge[keyPath: next]
                    if let module = byID[neighbor]?.moduleName, hiddenModules.contains(module) { continue }
                    if distances[neighbor] == nil {
                        distances[neighbor] = distance + 1
                        queue.append(neighbor)
                    }
                }
            }
            return distances
        }
        let before = distances(incoming, next: \.from)
        let after = distances(outgoing, next: \.to)
        var groups = [0: [focus]]
        for id in Set(before.keys).union(after.keys) where id != focus {
            let left = before[id] ?? Int.max
            let right = after[id] ?? Int.max
            groups[left <= right ? -left : right, default: []].append(id)
        }

        func card(_ id: String) -> MemoryGraphCard? {
            guard let node = byID[id] else { return nil }
            let inputs = incoming[id, default: []]
            let outputs = outgoing[id, default: []]
            let retainers = Set(inputs.filter { $0.strength == .strong }.map(\.from))
            let role: MemoryRetentionRole
            if cycles[id] != nil { role = .cycle }
            else if retainers.count > 1 { role = .shared }
            else if !retainers.isEmpty { role = .held }
            else if outputs.contains(where: { $0.strength == .strong }) || inputs.isEmpty { role = .owner }
            else { role = .held }
            return MemoryGraphCard(node: node, role: role, incoming: inputs.count, outgoing: outputs.count,
                                   reachesFocus: before[id] != nil, reachedFromFocus: after[id] != nil)
        }

        let limit = max(1, columnLimit)
        let columns = groups.keys.sorted().map { distance in
            let cards = groups[distance, default: []].compactMap(card).sorted { a, b in
                if a.role != b.role {
                    let roles = MemoryRetentionRole.allCases
                    return (roles.firstIndex(of: a.role) ?? 0) < (roles.firstIndex(of: b.role) ?? 0)
                }
                let aCount = a.incoming + a.outgoing, bCount = b.incoming + b.outgoing
                return aCount != bCount ? aCount > bCount : (a.node.title, a.id) < (b.node.title, b.id)
            }
            return MemoryGraphColumn(distance: distance, cards: Array(cards.prefix(limit)), overflow: max(0, cards.count - limit))
        }
        let shown = Set(columns.flatMap { $0.cards.map(\.id) })
        let links = shown.sorted().flatMap { id in outgoing[id, default: []].filter { shown.contains($0.to) } }
        return MemoryGraphLayout(columns: columns, references: links, cycles: cycles)
    }

    /// Strongly connected components of the ownership graph, without recursive traversal.
    private static func strongCycles(_ references: [MemoryGraphReference]) -> [String: Int] {
        let strong = references.filter { $0.strength == .strong }
        let forward = Dictionary(grouping: strong, by: \.from).mapValues { $0.map(\.to) }
        let reverse = Dictionary(grouping: strong, by: \.to).mapValues { $0.map(\.from) }
        var order: [String] = []
        var visited: Set<String> = []
        for root in forward.keys where !visited.contains(root) {
            var stack = [(root, false)]
            while let (id, exiting) = stack.popLast() {
                if exiting { order.append(id) }
                else if visited.insert(id).inserted {
                    stack.append((id, true))
                    stack.append(contentsOf: forward[id, default: []].map { ($0, false) })
                }
            }
        }
        visited.removeAll()
        var components: [String: Int] = [:]
        for root in order.reversed() where visited.insert(root).inserted {
            var pending = [root]
            var component: [String] = []
            while let id = pending.popLast() {
                component.append(id)
                for previous in reverse[id, default: []] where visited.insert(previous).inserted { pending.append(previous) }
            }
            if component.count > 1 || forward[root, default: []].contains(root) {
                let index = components.count
                component.forEach { components[$0] = index }
            }
        }
        return components
    }
}
