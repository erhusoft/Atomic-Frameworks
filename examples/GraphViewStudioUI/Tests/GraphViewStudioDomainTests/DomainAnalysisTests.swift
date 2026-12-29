import XCTest
@testable import GraphViewStudioDomain

@MainActor
final class DomainAnalysisTests: XCTestCase {
    /// The sample project the AppKit studio shipped with: a few dozen Swift files in several modules.
    private var sampleFolder: URL {
        let package = URL(fileURLWithPath: #filePath)  // …/GraphViewStudioUI/Tests/GraphViewStudioDomainTests/
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return package.deletingLastPathComponent()
            .appendingPathComponent("GraphViewStudio/Samples/TaskFlow/Sources/TaskFlow", isDirectory: true)
    }

    private func analyze() async throws -> DomainAnalysisOffer {
        let session = DomainStudioSession()
        session.verifiesCallsWithCompiler = false
        return try await session.analyzeSwiftFolder(at: sampleFolder)
    }

    func testAnalysisOffersKindsModulesAndRelationsWithCounts() async throws {
        guard FileManager.default.fileExists(atPath: sampleFolder.path) else {
            throw XCTSkip("The TaskFlow sample is not next to this package.")
        }
        let offer = try await analyze()
        XCTAssertFalse(offer.title.isEmpty)
        XCTAssertFalse(offer.kinds.isEmpty)
        XCTAssertTrue(offer.kinds.contains { $0.id == GraphBuiltins.function.id && $0.count > 0 })
        XCTAssertTrue(offer.kinds.contains { $0.id == GraphBuiltins.file.id && $0.count > 0 })
        XCTAssertFalse(offer.modules.isEmpty)
        XCTAssertFalse(offer.relations.isEmpty)
        XCTAssertNil(offer.callSummary, "without the compiler the calls are only estimated")
        XCTAssertEqual(offer.sourceDirectory, sampleFolder.standardizedFileURL.path)

        let everything = offer.totals(for: .everything)
        XCTAssertGreaterThan(everything.nodes, 50)
        XCTAssertGreaterThan(everything.links, 0)
        var none = DomainMapSelection.everything
        for kind in offer.kinds { none.setKind(kind.id, included: false) }
        XCTAssertEqual(offer.totals(for: none).nodes, 0)
    }

    func testAdoptingAnAnalysisOpensTheMapAndRemembersWhatWasLeftOut() async throws {
        guard FileManager.default.fileExists(atPath: sampleFolder.path) else {
            throw XCTSkip("The TaskFlow sample is not next to this package.")
        }
        let session = DomainStudioSession()
        session.verifiesCallsWithCompiler = false
        let offer = try await session.analyzeSwiftFolder(at: sampleFolder)
        let path = offer.sourceDirectory!

        var selection = DomainMapSelection.everything
        selection.setModule("Networking", included: false)
        let snapshot = try session.adoptAnalysis(offer, selection: selection, asNewMap: true)
        XCTAssertGreaterThan(snapshot.nodes.count, 0)
        XCTAssertFalse(snapshot.nodes.contains { $0.moduleName == "Networking" })
        XCTAssertEqual(session.mapSelection.excludedModules, ["Networking"])
        XCTAssertEqual(session.rememberedSelection(forProjectAt: path).excludedModules, ["Networking"])
        XCTAssertEqual(session.sourceDirectory, path)

        // Generating again over the open map keeps its project and leaves the same module out.
        let again = try await session.analyzeSwiftFolder(at: sampleFolder)
        let replaced = try session.adoptAnalysis(again, selection: session.mapSelection, asNewMap: false)
        XCTAssertEqual(replaced.projectName, snapshot.projectName)
        XCTAssertFalse(replaced.nodes.contains { $0.moduleName == "Networking" })

        // Refreshing analyzes the folder again and leaves the open map as it is.
        let parsed = try await session.refreshFromSources()
        XCTAssertGreaterThan(parsed, 0)
        XCTAssertEqual(session.makeSnapshot().nodes.count, replaced.nodes.count)
        UserDefaults.standard.removeObject(forKey: MapSelectionStore.keyPrefix + path)
    }
}
