import Foundation
import Testing
@testable import GraphViewStudioDomain

struct ReferenceExplorationTests {
    @Test func sourceTreeKeepsTriggerCategoriesBranchesAndCallOrder() throws {
        func function(_ name: String, flow: FunctionFlow) -> ProjectMap.Node {
            ProjectMap.Node(id: name, kind: .function, name: name, path: "Sources/TaskFlow/App/Launch.swift", line: 1,
                            documentation: nil, inputs: [], output: nil, unresolvedCalls: [],
                            properties: [FunctionFlow.property: flow.lines])
        }
        let launch = function("launch", flow: FunctionFlow(
            conditions: [.init(kind: .if, text: "signedIn", line: 2, column: 5, parent: nil, branches: ["then", "else"])],
            actions: [
                .init(name: "setup", line: 1, column: 7, parent: nil, targets: ["setup"]),
                .init(name: "showHome", line: 3, column: 9, parent: .init(condition: 0, branch: 0), targets: []),
                .init(name: "showLogin", line: 5, column: 9, parent: .init(condition: 0, branch: 1), targets: [])
            ]))
        let setup = function("setup", flow: FunctionFlow(conditions: [], actions: [
            .init(name: "setup", line: 2, column: 5, parent: nil, targets: ["setup"])
        ]))
        let tree = DomainFlowTree(map: ProjectMap(version: 1, project: "TaskFlow", nodes: [launch, setup], edges: []))

        #expect(tree.triggerSections(query: "launch").first?.category == .entryPoint)
        #expect(tree.triggers.map(\.id) == ["launch"])
        let rows = tree.rows(from: "launch")
        #expect(rows.map(\.title) == ["launch", "setup", "if signedIn", "then", "showHome", "else", "showLogin"])
        #expect(rows.map(\.depth) == [0, 1, 1, 2, 3, 2, 3])
        let call = try #require(rows.first { $0.title == "setup" })
        #expect(call.hasChildren && !call.isExpanded)
        let recursion = try #require(tree.rows(from: "launch", expanded: [call.id]).first { $0.kind == .recursion })
        #expect(!recursion.hasChildren)
    }

    @MainActor
    @Test func memoryUsesDirectionalColumnsAndOnlyStrongLinksCloseRetainCycles() throws {
        let session = DomainStudioSession()
        let owner = try session.addNode(title: "Owner", module: "App", documentation: "").id
        let first = try session.addNode(title: "First", module: "App", documentation: "").id
        let second = try session.addNode(title: "Second", module: "App", documentation: "").id
        let leaf = try session.addNode(title: "Leaf", module: "App", documentation: "").id
        _ = try session.connect(from: owner, to: first, label: "owns")
        _ = try session.connect(from: first, to: second, label: "strong reference")
        _ = try session.connect(from: second, to: first, label: "weak reference")
        _ = try session.connect(from: first, to: leaf, label: "retains")
        _ = try session.connect(from: second, to: leaf, label: "owns")

        let original = session.referenceExplorer().memory(focus: first, depth: 2)
        let cards = original.columns.flatMap(\.cards)
        #expect(original.columns.map(\.distance) == [-1, 0, 1])
        #expect(cards.first { $0.id == owner }?.role == .owner)
        #expect(cards.first { $0.id == leaf }?.role == .shared)
        #expect(cards.first { $0.id == owner }?.reachesFocus == true)
        #expect(cards.first { $0.id == owner }?.reachedFromFocus == false)
        #expect(cards.first { $0.id == leaf }?.reachesFocus == false)
        #expect(cards.first { $0.id == leaf }?.reachedFromFocus == true)
        #expect(cards.first { $0.id == first }?.incoming == 2)
        #expect(original.references.filter { original.isCycle($0) }.isEmpty)

        _ = try session.connect(from: second, to: first, label: "retains")
        let cycle = session.referenceExplorer().memory(focus: first, depth: 2)
        #expect(Set(cycle.columns.flatMap(\.cards).filter { $0.role == .cycle }.map(\.id)) == [first, second])
        #expect(cycle.references.filter { cycle.isCycle($0) }.count == 2)
        #expect(!cycle.references.filter { $0.strength == .weak }.contains { cycle.isCycle($0) })
    }

    @MainActor
    @Test func callMapOffersIncomingAndOutgoingBranchesAcrossFilesAndStopsRecursion() throws {
        let session = DomainStudioSession()
        let a = try session.addNode(title: "Build", module: "Compiler", documentation: "").id
        let b = try session.addNode(title: "Parse", module: "Compiler", documentation: "").id
        let c = try session.addNode(title: "Resolve", module: "Compiler", documentation: "").id
        _ = try session.connect(from: a, to: b, label: "calls")
        _ = try session.connect(from: b, to: c, label: "calls")
        _ = try session.connect(from: c, to: b, label: "calls")
        let explorer = session.referenceExplorer()
        #expect(explorer.branches(from: [b], direction: .callers).map(\.node.id) == [a, c])
        let branch = try #require(explorer.branches(from: [b], direction: .callees).first)
        #expect(branch.node.id == c)
        #expect(branch.hasChildren)
        let repeated = try #require(explorer.branches(from: branch.path, direction: .callees).first)
        #expect(repeated.node.id == b && repeated.repeated && !repeated.hasChildren)
        #expect(explorer.search("parse compiler").map(\.id) == [b])
        #expect(CallMapNodeStyle.allCases == [.cards, .symbols, .compact])

        let fileA = ProjectMap.Node(id: "a.swift", kind: .file, name: "A.swift", path: "A.swift", line: nil,
                                    documentation: nil, inputs: [], output: nil, unresolvedCalls: [])
        let fileB = ProjectMap.Node(id: "b.swift", kind: .file, name: "B.swift", path: "B.swift", line: nil,
                                    documentation: nil, inputs: [], output: nil, unresolvedCalls: [])
        let f = ProjectMap.Node(id: "f", kind: .function, name: "f()", path: fileA.path, line: 1,
                                documentation: nil, inputs: [], output: nil, unresolvedCalls: [])
        let g = ProjectMap.Node(id: "g", kind: .function, name: "g()", path: fileB.path, line: 1,
                                documentation: nil, inputs: [], output: nil, unresolvedCalls: [])
        let fileMap = ProjectMap(version: 1, project: "Files", nodes: [fileA, fileB, f, g], edges: [
            .init(from: fileA.id, to: f.id, kind: .contains),
            .init(from: fileB.id, to: g.id, kind: .contains),
            .init(from: f.id, to: g.id, kind: .candidateCall)
        ])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try JSONEncoder().encode(fileMap).write(to: url)
        _ = try session.openJSONMap(at: url)
        let files = session.referenceExplorer()
        #expect(files.branches(from: [fileA.id], direction: .callees).map(\.node.id) == [fileB.id])
        #expect(files.branches(from: [g.id], direction: .callers).map(\.node.id) == [f.id])
    }

    @MainActor
    @Test func typeAppearanceAndPortsSurviveSavingAndReopeningJSON() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let id = "editable"
        let node = ProjectMap.Node(id: id, kind: .custom, name: "Editable", path: "", line: nil,
                                   documentation: nil, inputs: [], output: nil, unresolvedCalls: [], module: "App")
        let map = ProjectMap(version: 1, project: "Types", nodes: [node], edges: [], editable: true,
                             nodeTypes: [.init(id: "node", name: "Node"), .init(id: "output", name: "Output")])
        let input = directory.appendingPathComponent("original.json")
        try JSONEncoder().encode(map).write(to: input)
        let session = DomainStudioSession()
        _ = try session.openJSONMap(at: input)
        _ = try session.setNodeType(id, to: "output")
        let edited = try session.updateNodeType("output", colorHex: "#123456", shape: .diamond, symbol: "bolt.fill")
        #expect(edited.nodes.first?.shape == .diamond)
        #expect(edited.nodes.first?.symbolName == "bolt.fill")
        _ = try session.addPort(to: id, named: " output ")
        #expect(throws: ProjectMap.MapError.self) { try session.addPort(to: id, named: "output") }
        #expect(session.ports(for: id) == ["output"])

        let url = directory.appendingPathComponent("copy.json")
        let saved = try session.saveMap(to: url)
        #expect(saved.fileURL == url && !saved.isEdited)
        let reopened = DomainStudioSession()
        _ = try reopened.openJSONMap(at: url)
        let savedNode = try #require(reopened.referenceExplorer().node(id))
        #expect(savedNode.typeID == "output")
        #expect(savedNode.shape == .diamond && savedNode.symbolName == "bolt.fill")
        #expect(savedNode.color == NodeAppearance.color(from: "#123456"))
        #expect(reopened.ports(for: id) == ["output"])
    }
}
