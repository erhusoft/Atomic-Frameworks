import Foundation
import Testing
@testable import GraphViewStudioDomain

@MainActor
struct StudioSessionEditingTests {
    private func sample() throws -> DomainProjectSnapshot {
        try DomainStudioSession().loadBuiltInSample()
    }

    @Test func connectionsOfANodeLeaveContainmentOutAndCanBeRelabeledAndRemoved() throws {
        let session = DomainStudioSession()
        let snapshot = try session.loadBuiltInSample()
        let app = try #require(snapshot.nodes.first { $0.title == "StudioApp" })
        let original = session.connections(for: app.id)
        #expect(original.map(\.label) == ["hosts", "owns"])

        let hosts = try #require(original.first { $0.label == "hosts" })
        let relabeled = try session.updateConnection(hosts, from: hosts.from, to: hosts.to, label: "presents")
        #expect(relabeled.isEdited)
        #expect(session.connections(for: app.id).map(\.label) == ["presents", "owns"])
        #expect(relabeled.edges.count == snapshot.edges.count)

        let relabeledConnection = try #require(session.connections(for: app.id).first { $0.label == "presents" })
        let removed = try session.removeConnection(relabeledConnection)
        #expect(removed.edges.count == snapshot.edges.count - 1)
        #expect(session.connections(for: app.id).map(\.label) == ["owns"])
        #expect(!removed.edges.contains { $0.from == app.id && $0.label == "presents" })
        #expect(removed.edges.contains { $0.from == app.id && $0.label == "owns" })
    }

    @Test func removingAConnectionThatIsGoneThrows() throws {
        let session = DomainStudioSession()
        _ = try session.loadBuiltInSample()
        let app = try #require(session.makeSnapshot().nodes.first { $0.title == "StudioApp" })
        let hosts = try #require(session.connections(for: app.id).first { $0.label == "hosts" })
        _ = try session.removeConnection(hosts)
        #expect(throws: (any Error).self) { try session.removeConnection(hosts) }
    }

    @Test func exportedGraphReadsBackWithTheSameNodesAndLinks() throws {
        let session = DomainStudioSession()
        let snapshot = try session.loadBuiltInSample()
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("graph-\(UUID().uuidString).graph.json")
        defer { try? FileManager.default.removeItem(at: url) }

        try session.exportGraph(to: url)

        let document = try JSONGraphSource(url: url).load()
        #expect(document.nodes.count == snapshot.nodes.count)
        #expect(document.links.count == snapshot.edges.count)
        #expect(Set(document.nodes.map(\.label)) == Set(snapshot.nodes.map(\.title)))
    }
}
