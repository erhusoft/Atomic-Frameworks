import Foundation
import Testing
@testable import GraphViewStudioDomain

struct VisualModeDataTests {
    @Test func timelineUsesSourceDatesAndFiltersDeclarationsWithTheirFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let dates = [Date(timeIntervalSince1970: 1_700_000_000), Date(timeIntervalSince1970: 1_709_000_000)]
        for (index, name) in ["First.swift", "Second.swift"].enumerated() {
            let url = folder.appendingPathComponent(name)
            try Data().write(to: url)
            try FileManager.default.setAttributes([.modificationDate: dates[index]], ofItemAtPath: url.path)
        }
        let nodes = [
            ProjectMap.Node(id: "first", kind: .file, name: "First.swift", path: "First.swift", line: nil,
                            documentation: nil, inputs: [], output: nil, unresolvedCalls: []),
            ProjectMap.Node(id: "second", kind: .file, name: "Second.swift", path: "Second.swift", line: nil,
                            documentation: nil, inputs: [], output: nil, unresolvedCalls: []),
            ProjectMap.Node(id: "action", kind: .function, name: "action", path: "First.swift", line: 1,
                            documentation: nil, inputs: [], output: nil, unresolvedCalls: [])
        ]
        let map = ProjectMap(version: 1, project: "History", nodes: nodes, edges: [], sourceDirectory: folder.path)
        let datesByID = MapTimeline.keys(for: map, mapURL: nil)
        let timeline = ForceGraphTimeline(keys: datesByID.keys, isDate: datesByID.isDate)
        #expect(timeline.isDate)
        #expect(timeline.visibleIDs(at: timeline.range.lowerBound) == ["first", "action"])
        #expect(timeline.buckets().map(\.added) == [2, 1])
        #expect(timeline.visibleIDs(at: timeline.range.upperBound) == ["first", "second", "action"])
    }

    @Test func flowProjectionAnchorsConnectionsAtTheEventAndTargetScreen() throws {
        var design = FlowDesign()
        let login = design.addScreen(named: "Login")
        let home = design.addScreen(named: "Home")
        let submit = design.addEvent(to: login, title: "Sign in", kind: "Button")
        design.startScreen = login
        let link = design.addLink(from: submit, to: home)
        _ = try #require(link)
        let scene = DomainUserFlow(flow: UserFlow().applying(design), hidingSourceOf: [])
        let from = try #require(scene.screens.first { $0.id == login })
        let to = try #require(scene.screens.first { $0.id == home })
        let arrow = try #require(scene.links.first { $0.event == submit })
        #expect(from.frame.minX < to.frame.minX)
        #expect(arrow.source.x == from.frame.maxX)
        #expect(arrow.target.x == to.frame.minX)
        #expect(arrow.kind == .planned)
    }
}
