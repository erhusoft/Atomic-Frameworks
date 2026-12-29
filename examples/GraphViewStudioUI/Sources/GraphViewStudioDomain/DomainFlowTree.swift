import Foundation

/// One visible row of the Tree view.
public struct FlowTreeRow: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        /// The root: the function the tree starts from.
        case trigger
        /// A condition or loop: `if`, `guard`, `switch`, `for`, `while`, `repeat`, `do`.
        case condition
        /// One branch of a condition: `then`, `else`, a `case`, a loop body, a `catch`.
        case branch
        /// A call; it opens into the called function's flow.
        case action
        /// One of the functions an ambiguous call may reach.
        case candidate
        /// A call back into a function already open above it: the tree stops there.
        case recursion
    }

    /// The row's path from the root, stable while the map does not change: the key for opening and closing it.
    public let id: String
    public let depth: Int
    public let kind: Kind
    public let title: String
    /// The type the row's function is declared in (`AppCoordinator`), shown before its name.
    public let owner: String?
    /// The function node the row stands for: the root, a call's single target, a candidate.
    public let nodeID: String?
    /// The module of ``nodeID``, when it has one.
    public let module: String?
    /// The source line of a condition or call, in the function it is written in.
    public let line: Int?
    public let hasChildren: Bool
    public let isExpanded: Bool
    /// Where the row is written, for a condition, a branch or a call.
    var origin: FlowRowOrigin? = nil
}

/// A place in the flow of a function: one of its conditions, a branch of it, or one of its calls.
enum FlowRowOrigin: Equatable, Sendable {
    case condition(function: String, index: Int)
    case branch(function: String, condition: Int, branch: Int)
    case action(function: String, index: Int)
}

/// What the details of a row of the tree say about it, besides what its function does.
public struct FlowRowDetails: Equatable, Sendable {
    public struct Line: Equatable, Sendable {
        public let text: String
        public var note: String? = nil
        /// Whether it is code.
        public var isCode = false
    }

    public struct Section: Equatable, Sendable, Identifiable {
        public var id: String { title }
        public let title: String
        public let lines: [Line]
    }

    /// The row in words: `Condition`, `Possible target`.
    public let kind: String
    public let title: String
    public let module: String?
    /// `path:line` of what is written in the source, for a row that stands for no function.
    public let location: String?
    public let sections: [Section]
}

/// Source-backed Tree data for a map, independent of the workspace's view state.
public struct DomainFlowTree: Sendable {
    private let index: FlowTreeIndex

    init(map: ProjectMap) {
        var index = FlowTreeIndex()
        var called = Set<String>()
        var inputs: [String: [String]] = [:]
        var uiEvents: [String: String] = [:]
        // Functions, and UI events (custom nodes the generator marks with a `ui` property), have flows.
        for node in map.nodes where node.kind == .function || node.properties?["ui"] != nil {
            inputs[node.id] = node.inputs
            uiEvents[node.id] = node.properties?["ui"]?.first
            index.titles[node.id] = node.name
            index.places[node.id] = (node.path, node.line)
            index.modules[node.id] = node.module ?? ProjectMap.moduleName(forPath: node.path)
            guard let lines = node.properties?[FunctionFlow.property] else { continue }
            let flow = FunctionFlow(lines: lines)
            index.flows[node.id] = flow
            for action in flow.actions { called.formUnion(action.targets) }
        }
        // A function's owner is the type or extension that contains it.
        let names = Dictionary(map.nodes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for edge in map.edges where edge.kind == .connection && edge.type == GraphBuiltins.contains.id && index.titles[edge.to] != nil {
            guard let owner = names[edge.from], owner.kind != .file else { continue }
            index.owners[edge.to] = owner.name.hasPrefix("extension ") ? String(owner.name.dropFirst(10)) : owner.name
        }
        // Entry points by name first (`launch`, `main`), then the rest by name.
        let triggers = index.flows.keys.filter { !called.contains($0) }.sorted {
            let first = FlowEventCatalog.entryNames.contains(index.titles[$0] ?? "") ? 0 : 1
            let second = FlowEventCatalog.entryNames.contains(index.titles[$1] ?? "") ? 0 : 1
            return (first, index.titles[$0] ?? $0, $0) < (second, index.titles[$1] ?? $1, $1)
        }
        for id in triggers {
            let title = index.titles[id] ?? id
            let category = TriggerCategory.categorize(name: title, inputs: inputs[id] ?? [], uiEvent: uiEvents[id])
            let flow = index.flows[id]
            index.listings.append(TriggerListing(id: id, title: index.owners[id].map { "\($0).\(title)" } ?? title, module: index.modules[id],
                                                 category: category, conditions: flow?.conditions.count ?? 0,
                                                 actions: flow?.actions.count ?? 0))
        }
        self.index = index
    }

    public var triggers: [TriggerListing] { index.listings }

    public func hasFlow(for id: String) -> Bool { index.flows[id] != nil }

    public func triggerSections(query: String, hiddenModules: Set<String> = [],
                                collapsed: Set<TriggerCategory> = []) -> [TriggerSection] {
        TriggerOutline.sections(triggers, query: query, hiddenModules: hiddenModules, collapsed: collapsed)
    }

    public func rows(from root: String, expanded: Set<String> = [], collapsed: Set<String> = [],
                     openAll: Bool = false) -> [FlowTreeRow] {
        let state = FlowTreeState(expanded: expanded, collapsed: collapsed)
        return FlowTreeBuilder(index: index, state: state, limit: 5_000).rows(from: root, openAll: openAll)
    }

    // MARK: Details

    /// What a row is, where it is written and what it leads to.
    public func details(of row: FlowTreeRow) -> FlowRowDetails {
        var sections: [FlowRowDetails.Section] = []
        var title = row.nodeID.map(qualifiedTitle) ?? row.title, module = row.module, location: String?
        func add(_ title: String, _ lines: [FlowRowDetails.Line]) { sections.append(.init(title: title, lines: lines)) }
        func locate(_ function: String, _ line: Int) {
            guard row.nodeID == nil else { return }
            let path = index.places[function]?.path ?? ""
            location = path.isEmpty ? "L\(line)" : "\(path):\(line)"
            module = index.modules[function]
        }
        switch row.origin {
        case let .condition(function, position)?:
            guard let flow = index.flows[function], flow.conditions.indices.contains(position) else { break }
            let condition = flow.conditions[position]
            locate(function, condition.line)
            add("Condition", [.init(text: condition.text.isEmpty ? condition.kind.rawValue : condition.text,
                                    note: "\(condition.kindTitle), line \(condition.line) in \(qualifiedTitle(function))", isCode: true)])
            add("Branches", condition.branches.enumerated().map { branch, name in
                let count = calls(in: SwiftFlowScope(condition: position, branch: branch), of: flow).count
                return .init(text: name, note: "\(condition.meaning(ofBranch: name)) · \(Self.counted(count, "action"))", isCode: true)
            })
            let test = SwiftFlowScope(condition: position, branch: SwiftFlowScope.test)
            add("Calls in the condition", flow.actions.filter { $0.parent == test }.sorted(by: Self.isBefore).map(line))
        case let .branch(function, position, branch)?:
            guard let flow = index.flows[function], flow.conditions.indices.contains(position),
                  flow.conditions[position].branches.indices.contains(branch) else { break }
            let condition = flow.conditions[position]
            locate(function, condition.line)
            title = condition.branches[branch]
            let whole = condition.text.isEmpty ? condition.kind.rawValue : "\(condition.kind.rawValue) \(condition.text)"
            add("Branch", [.init(text: condition.meaning(ofBranch: title),
                                 note: "Of \(whole) at line \(condition.line) in \(qualifiedTitle(function))")])
            add("Actions", calls(in: SwiftFlowScope(condition: position, branch: branch), of: flow).map(line))
        case let .action(function, position)?:
            guard let flow = index.flows[function], flow.actions.indices.contains(position) else { break }
            let call = flow.actions[position]
            locate(function, call.line)
            let place = "Called at line \(call.line) in \(qualifiedTitle(function))"
            let targets = call.targets.filter { index.titles[$0] != nil }
            if row.kind == .recursion {
                add("Recursion", [.init(text: "Calls back into a function already open above: the tree stops here.", note: place)])
            } else if targets.count > 1 {
                add("Call", [.init(text: place)])
                add("Possible targets", targets.map { target in
                    let line = index.places[target]?.line.map { " · L\($0)" } ?? ""
                    return .init(text: qualifiedTitle(target), note: (index.modules[target] ?? "Root") + line, isCode: true)
                })
            } else {
                let isOutside = "Calls something outside the project, or a call that could not be resolved."
                add("Call", [.init(text: place, note: targets.isEmpty ? isOutside : nil)])
            }
        case nil:
            if row.kind == .candidate {
                add("Possible target", [.init(text: "One of the functions an ambiguous call may reach.")])
            } else if row.kind == .recursion {
                add("Recursion", [.init(text: "Calls back into a function already open above: the tree stops here.")])
            } else if let id = row.nodeID {
                if let trigger = triggers.first(where: { $0.id == id }) {
                    add("Trigger", [.init(text: trigger.category.title, note: trigger.category.summary)])
                } else {
                    add("Trigger", [.init(text: "The root of the tree: the flow starts here, though calls in the project reach it too.")])
                }
                let flow = index.flows[id], reach = reach(of: id)
                let body = "\(Self.counted(flow?.conditions.count ?? 0, "condition")), \(Self.counted(flow?.actions.count ?? 0, "action")) in its body"
                add("Flow", [.init(text: body, note: reach.functions == 0 ? "Reaches no other function in the project."
                    : "Reaches \(Self.counted(reach.functions, "function")) in \(Self.counted(reach.modules.count, "module")): "
                        + reach.modules.joined(separator: ", "))])
            }
        }
        return FlowRowDetails(kind: row.kind.name, title: title, module: module, location: location, sections: sections)
    }

    private func qualifiedTitle(_ id: String) -> String {
        let title = index.titles[id] ?? id
        return index.owners[id].map { "\($0).\(title)" } ?? title
    }

    /// The calls in a branch, those in the conditions inside it included, in source order.
    private func calls(in scope: SwiftFlowScope, of flow: FunctionFlow) -> [FunctionFlow.Action] {
        flow.actions.filter { SwiftFlowCondition.scope($0.parent, isIn: scope, of: flow) }.sorted(by: Self.isBefore)
    }

    private func line(_ call: FunctionFlow.Action) -> FlowRowDetails.Line {
        let targets = call.targets.filter { index.titles[$0] != nil }
        let leads = targets.count == 1 ? "→ \(qualifiedTitle(targets[0]))"
            : targets.isEmpty ? "Outside the project" : "→ \(targets.count) possible targets"
        return .init(text: "L\(call.line)  \(call.name)", note: leads, isCode: true)
    }

    /// The other functions a function can end up calling, and their modules.
    private func reach(of id: String) -> (functions: Int, modules: [String]) {
        var seen: Set<String> = [id]
        var queue = [id]
        var cursor = 0
        while cursor < queue.count {
            for action in index.flows[queue[cursor]]?.actions ?? [] {
                for target in action.targets where index.titles[target] != nil && seen.insert(target).inserted { queue.append(target) }
            }
            cursor += 1
        }
        let reached = queue.dropFirst()
        return (reached.count, Set(reached.compactMap { index.modules[$0] }).sorted())
    }

    private static func isBefore(_ a: FunctionFlow.Action, _ b: FunctionFlow.Action) -> Bool {
        (a.line, a.column) < (b.line, b.column)
    }

    private static func counted(_ count: Int, _ noun: String) -> String { "\(count) \(noun)\(count == 1 ? "" : "s")" }
}

extension SwiftFlowCondition {
    /// The kind in words: `if statement`, `for-in loop`.
    var kindTitle: String {
        switch kind {
        case .if: "if statement"
        case .guard: "guard statement"
        case .switch: "switch"
        case .for: "for-in loop"
        case .while: "while loop"
        case .repeat: "repeat-while loop"
        case .do: "do-catch"
        }
    }

    /// When the branch titled `title` runs.
    func meaning(ofBranch title: String) -> String {
        switch kind {
        case .if: title == "then" ? "When the condition holds" : "Otherwise"
        case .guard: "Otherwise: the guard fails and leaves the scope"
        case .switch: title == "default" ? "When no other case matches" : "When \(text) matches \(title)"
        case .for, .while, .repeat: "Each iteration"
        case .do:
            if title == "do" { "The body that may throw" } else if title == "catch" { "When any error is thrown" } else { "When an error is thrown: \(title)" }
        }
    }

    /// Whether `scope` lies in branch `branch` of the condition at `index`, directly or through nested conditions. The
    /// walk goes up the parents with a bound, so a malformed flow cannot loop.
    fileprivate static func scope(_ scope: SwiftFlowScope?, isIn branch: SwiftFlowScope, of flow: FunctionFlow) -> Bool {
        var current = scope
        var steps = 0
        while let next = current, steps <= flow.conditions.count {
            if next == branch { return true }
            guard flow.conditions.indices.contains(next.condition) else { return false }
            current = flow.conditions[next.condition].parent
            steps += 1
        }
        return false
    }
}

private extension FlowTreeRow.Kind {
    var name: String {
        switch self {
        case .trigger: "Trigger"
        case .condition: "Condition"
        case .branch: "Branch"
        case .action: "Action"
        case .candidate: "Possible target"
        case .recursion: "Recursion"
        }
    }
}

/// The functions the tree reads: their titles, modules and flows, decoded once per map.
private struct FlowTreeIndex: Sendable {
    var titles: [String: String] = [:]
    /// The file and the line each function is written in.
    var places: [String: (path: String, line: Int?)] = [:]
    /// The type or extension each function is declared in, by name.
    var owners: [String: String] = [:]
    var modules: [String: String] = [:]
    var flows: [String: FunctionFlow] = [:]
    var listings: [TriggerListing] = []
}

private struct FlowTreeState {
    var expanded: Set<String> = []
    var collapsed: Set<String> = []
}

/// Builds the rows with an explicit stack, so a chain of any depth builds without recursion.
private struct FlowTreeBuilder {
    /// A row still to emit and what it stands for.
    private struct Pending {
        enum Content {
            case function(String, asTrigger: Bool)
            case condition(function: String, index: Int)
            case branch(function: String, condition: Int, branch: Int)
            case action(function: String, index: Int)
            case candidate(String)
        }
        let id: String
        let depth: Int
        let content: Content
    }

    let index: FlowTreeIndex
    let state: FlowTreeState
    let limit: Int

    private func title(_ id: String) -> String { index.titles[id] ?? id }

    private func isOpen(_ id: String, byDefault: Bool, openAll: Bool) -> Bool {
        if openAll { return true }
        return byDefault ? !state.collapsed.contains(id) : state.expanded.contains(id)
    }

    /// The conditions and calls written directly in `scope` of `function`, in source order.
    private func items(of function: String, in scope: SwiftFlowScope?) -> [(id: String, content: Pending.Content, line: Int, column: Int)] {
        guard let flow = index.flows[function] else { return [] }
        var items: [(id: String, content: Pending.Content, line: Int, column: Int)] = []
        for (position, condition) in flow.conditions.enumerated() where condition.parent == scope {
            items.append(("c\(position)", .condition(function: function, index: position), condition.line, condition.column))
        }
        for (position, action) in flow.actions.enumerated() where action.parent == scope {
            items.append(("a\(position)", .action(function: function, index: position), action.line, action.column))
        }
        // In a condition's test the calls come first; elsewhere conditions and calls interleave as written.
        items.sort { ($0.line, $0.column, $0.id) < ($1.line, $1.column, $1.id) }
        return items
    }

    func rows(from root: String?, openAll: Bool) -> [FlowTreeRow] {
        guard let root, index.titles[root] != nil else { return [] }
        var rows: [FlowTreeRow] = []
        var stack = [Pending(id: "root", depth: 0, content: .function(root, asTrigger: true))]
        // The functions whose flow is open above the current row, with the depth of the row that opened each: a call
        // back into one of them is a recursion. Rows come out depth first, so the path is cut back to the row's depth.
        var path: [(depth: Int, function: String)] = []
        var open: [String: Int] = [:]
        func enter(_ function: String, at depth: Int) {
            path.append((depth, function))
            open[function, default: 0] += 1
        }
        while let pending = stack.popLast(), rows.count < limit {
            while let last = path.last, last.depth >= pending.depth {
                path.removeLast()
                open[last.function]! -= 1
                if open[last.function] == 0 { open[last.function] = nil }
            }
            var children: [Pending] = []
            let row: FlowTreeRow
            switch pending.content {
            case let .function(function, asTrigger):
                let items = items(of: function, in: nil)
                let expanded = !items.isEmpty && isOpen(pending.id, byDefault: asTrigger, openAll: openAll)
                if expanded {
                    children = items.map { Pending(id: pending.id + "/" + $0.id, depth: pending.depth + 1, content: $0.content) }
                    enter(function, at: pending.depth)
                }
                row = FlowTreeRow(id: pending.id, depth: pending.depth, kind: asTrigger ? .trigger : .candidate, title: title(function),
                                  owner: index.owners[function], nodeID: function, module: index.modules[function], line: nil,
                                  hasChildren: !items.isEmpty, isExpanded: expanded)
            case let .condition(function, position):
                let condition = index.flows[function]!.conditions[position]
                let tests = items(of: function, in: SwiftFlowScope(condition: position, branch: SwiftFlowScope.test))
                let hasChildren = !tests.isEmpty || !condition.branches.isEmpty
                let expanded = hasChildren && isOpen(pending.id, byDefault: true, openAll: openAll)
                if expanded {
                    children = tests.map { Pending(id: pending.id + "/" + $0.id, depth: pending.depth + 1, content: $0.content) }
                    children += condition.branches.indices.map {
                        Pending(id: pending.id + "/b\($0)", depth: pending.depth + 1,
                                content: .branch(function: function, condition: position, branch: $0))
                    }
                }
                let text = condition.text.isEmpty ? condition.kind.rawValue : "\(condition.kind.rawValue) \(condition.text)"
                row = FlowTreeRow(id: pending.id, depth: pending.depth, kind: .condition, title: text, owner: nil, nodeID: nil, module: nil,
                                  line: condition.line, hasChildren: hasChildren, isExpanded: expanded,
                                  origin: .condition(function: function, index: position))
            case let .branch(function, condition, branch):
                let items = items(of: function, in: SwiftFlowScope(condition: condition, branch: branch))
                let expanded = !items.isEmpty && isOpen(pending.id, byDefault: true, openAll: openAll)
                if expanded {
                    children = items.map { Pending(id: pending.id + "/" + $0.id, depth: pending.depth + 1, content: $0.content) }
                }
                row = FlowTreeRow(id: pending.id, depth: pending.depth, kind: .branch,
                                  title: index.flows[function]!.conditions[condition].branches[branch], owner: nil, nodeID: nil, module: nil,
                                  line: nil, hasChildren: !items.isEmpty, isExpanded: expanded,
                                  origin: .branch(function: function, condition: condition, branch: branch))
            case let .action(function, position):
                let action = index.flows[function]!.actions[position]
                let targets = action.targets.filter { index.titles[$0] != nil }
                if targets.count == 1, open[targets[0]] != nil {
                    row = FlowTreeRow(id: pending.id, depth: pending.depth, kind: .recursion, title: action.name, owner: index.owners[targets[0]], nodeID: targets[0],
                                      module: index.modules[targets[0]], line: action.line, hasChildren: false, isExpanded: false,
                                      origin: .action(function: function, index: position))
                    break
                }
                let opensInto: [Pending]
                if targets.count == 1 {
                    let target = targets[0]
                    opensInto = items(of: target, in: nil).map {
                        Pending(id: pending.id + "/" + $0.id, depth: pending.depth + 1, content: $0.content)
                    }
                } else {
                    opensInto = targets.map {
                        Pending(id: pending.id + "/t" + $0, depth: pending.depth + 1, content: .candidate($0))
                    }
                }
                let expanded = !opensInto.isEmpty && isOpen(pending.id, byDefault: false, openAll: openAll)
                if expanded {
                    children = opensInto
                    if targets.count == 1 { enter(targets[0], at: pending.depth) }
                }
                row = FlowTreeRow(id: pending.id, depth: pending.depth, kind: .action, title: action.name,
                                  owner: targets.count == 1 ? index.owners[targets[0]] : nil,
                                  nodeID: targets.count == 1 ? targets[0] : nil,
                                  module: targets.count == 1 ? index.modules[targets[0]] : nil, line: action.line,
                                  hasChildren: !opensInto.isEmpty, isExpanded: expanded,
                                  origin: .action(function: function, index: position))
            case let .candidate(function):
                if open[function] != nil {
                    row = FlowTreeRow(id: pending.id, depth: pending.depth, kind: .recursion, title: title(function), owner: index.owners[function], nodeID: function,
                                      module: index.modules[function], line: nil, hasChildren: false, isExpanded: false)
                    break
                }
                let items = items(of: function, in: nil)
                let expanded = !items.isEmpty && isOpen(pending.id, byDefault: false, openAll: openAll)
                if expanded {
                    children = items.map {
                        Pending(id: pending.id + "/" + $0.id, depth: pending.depth + 1, content: $0.content)
                    }
                    enter(function, at: pending.depth)
                }
                row = FlowTreeRow(id: pending.id, depth: pending.depth, kind: .candidate, title: title(function), owner: index.owners[function], nodeID: function,
                                  module: index.modules[function], line: nil, hasChildren: !items.isEmpty, isExpanded: expanded)
            }
            rows.append(row)
            stack.append(contentsOf: children.reversed())
        }
        return rows
    }
}
