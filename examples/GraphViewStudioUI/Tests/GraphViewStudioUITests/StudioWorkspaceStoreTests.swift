import Foundation
import Testing
import class AppKit.NSWindow
import protocol AppKit.NSWindowDelegate
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif
@testable import GraphViewStudioUI

@MainActor
struct StudioWorkspaceStoreTests {
    private func loadedSample() throws -> StudioWorkspaceStore {
        let store = StudioWorkspaceStore()
        store.loadBuiltInSample()
        #expect(store.lastError == nil)
        return store
    }

    @Test func pathFollowsTheMapLinksFromTheStartToTheSelectedNode() throws {
        let store = try loadedSample()
        let canvas = try #require(store.nodes.first { $0.title == "ForceGraphCanvas" })
        let app = try #require(store.nodes.first { $0.title == "StudioApp" })
        #expect(store.currentPath == nil)

        store.selectedNodeID = canvas.id
        store.startPathFromSelection()
        #expect(store.pathStartID == canvas.id)
        #expect(store.currentPath == nil, "the start is its own selection")

        // StudioApp hosts WorkspaceShellView, which embeds ForceGraphCanvas: that way the links are followed.
        let workspace = try #require(store.nodes.first { $0.title == "WorkspaceShellView" })
        store.clearPath()
        store.selectedNodeID = app.id
        store.startPathFromSelection()
        store.selectedNodeID = canvas.id
        #expect(store.currentPath?.nodes == [app.id, workspace.id, canvas.id])
        #expect(store.currentPath?.followsDirection == true)
        #expect(store.currentPath?.hops == 2)

        // The other way round no link leads, so the same path is offered against their direction.
        store.clearPath()
        store.selectedNodeID = canvas.id
        store.startPathFromSelection()
        store.selectedNodeID = app.id
        #expect(store.currentPath?.nodes == [canvas.id, workspace.id, app.id])
        #expect(store.currentPath?.followsDirection == false)

        store.clearPath()
        #expect(store.pathStartID == nil)
        #expect(store.currentPath == nil)
    }

    @Test func savingInThePlaceKeepsTheFileAndClearsTheEditedState() throws {
        let store = try loadedSample()
        #expect(store.isEdited)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("map-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        try store.saveMap(to: url)
        #expect(store.fileURL == url.standardizedFileURL)
        #expect(!store.isEdited)

        let title = store.nodes[0].title
        store.updateNode(id: store.nodes[0].id, title: "\(title)!", module: store.nodes[0].moduleName,
                         documentation: store.nodes[0].documentation)
        #expect(store.isEdited)
        #expect(store.saveMap())
        #expect(!store.isEdited)
        #expect(FileManager.default.fileExists(atPath: url.path))
    }

    @Test func replacingAnEditedMapWaitsForTheUser() throws {
        let store = try loadedSample()
        #expect(store.isEdited)
        var replaced = false

        store.performAfterConfirmingEdits { replaced = true }
        #expect(store.isConfirmingReplacement)
        #expect(!replaced)

        store.resolveReplacement(.cancel)
        #expect(!store.isConfirmingReplacement)
        #expect(!replaced)

        store.performAfterConfirmingEdits { replaced = true }
        store.resolveReplacement(.discard)
        #expect(replaced)
    }

    @Test func exportingTheCanvasWritesAPNGAtTwiceTheResolution() throws {
        let store = try loadedSample()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("canvas-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: url) }
        let zoom = store.zoom

        try store.exportCanvasPNG(to: url)

        let data = try Data(contentsOf: url)
        // A PNG starts with its 8-byte signature; the width and the height follow the chunk header.
        #expect(Array(data.prefix(8)) == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        func dimension(at offset: Int) -> Int {
            data[offset..<offset + 4].reduce(0) { $0 << 8 | Int($1) }
        }
        #expect(dimension(at: 16) == 3200)
        #expect(dimension(at: 20) == 2000)
        #expect(!store.isExportingCanvas)
        #expect(store.zoom == zoom && store.panX == 0 && store.panY == 0)
    }
}

@MainActor
struct FlowEditingStoreTests {
    private func freshStore() -> StudioWorkspaceStore {
        let store = StudioWorkspaceStore(defaults: UserDefaults(suiteName: "flow-tests-\(UUID().uuidString)")!)
        store.loadBuiltInSample()
        #expect(store.lastError == nil)
        return store
    }

    private func item(where matches: (FlowLibraryItem) -> Bool) -> FlowLibraryItem? {
        FlowLibrary.items.first(where: matches)
    }

    /// A planned screen with a planned Button trigger, selected so steps can be added to it.
    @discardableResult
    private func plannedTrigger(in store: StudioWorkspaceStore) -> (screen: String, event: String) {
        let screenItem = item { $0.screenTemplate != nil }!
        store.addFlowLibraryItem(screenItem.id, category: .screens)
        let screen = store.userFlow.screens.first { FlowDesign.isPlanned($0.id) }!
        store.selectFlow(screen: screen.id)
        let eventItem = item { $0.eventKind == "Button" }!
        store.addFlowLibraryItem(eventItem.id, category: .triggers)
        let event = store.userFlow.screens.first { $0.id == screen.id }!.events.first { FlowDesign.isPlanned($0.id) }!
        store.selectFlow(screen: screen.id, event: event.id)
        return (screen.id, event.id)
    }

    @Test func plannedScreensTriggersAndStepsAreAddedAndEdited() throws {
        let store = freshStore()
        let (screen, event) = plannedTrigger(in: store)
        let stepItem = try #require(item { if case .action(.setVariable) = $0.content { return true } else { return false } })
        store.addFlowLibraryItem(stepItem.id, category: .actions)
        store.addFlowLibraryItem(stepItem.id, category: .actions)
        let steps = store.flowDesign.children(of: FlowDesign.Container(event: event))
        #expect(steps.count == 2)

        store.editFlow { design in
            design.setAction(steps[0].id, .setVariable(name: "count", expression: "1"))
            design.move(steps[0].id, by: 1)
            design.setStartScreen(screen)
            design.rename(event, to: "Sign in")
            design.setComment(event, "entry point")
            design.toggleDisabled(steps[1].id)
        }
        let edited = store.flowDesign
        // The edited step was moved under the other one.
        #expect(edited.children(of: FlowDesign.Container(event: event)).last?.action == .setVariable(name: "count", expression: "1"))
        #expect(edited.children(of: FlowDesign.Container(event: event)).count == 2)
        #expect(edited.startScreen == screen)
        #expect(edited.events.first { $0.id == event }?.title == "Sign in")
        #expect(edited.presentation(of: event)?.comment == "entry point")
        #expect(edited.presentation(of: steps[1].id)?.disabled == true)
        // The diagram follows: the planned screen is the start, and its trigger is renamed.
        #expect(store.userFlow.screens.first { $0.id == screen }?.events.first { $0.id == event }?.title == "Sign in")
    }

    @Test func removingAStepDropsTheSelectionAndAPlannedTriggerDuplicatesWithItsSteps() throws {
        let store = freshStore()
        let (_, event) = plannedTrigger(in: store)
        let alert = try #require(item { if case .action(.showAlert) = $0.content { return true } else { return false } })
        store.addFlowLibraryItem(alert.id, category: .actions)
        let step = try #require(store.flowDesign.children(of: FlowDesign.Container(event: event)).first)
        store.selectFlow(screen: store.flowSelectedScreen!, event: event, step: step.id)
        #expect(store.flowSelectedStep == step.id)

        var copy: String?
        store.editFlow { copy = $0.duplicate(event) }
        let copied = try #require(copy)
        #expect(store.flowDesign.events.filter { FlowDesign.isPlanned($0.id) }.count == 2)
        #expect(store.flowDesign.children(of: FlowDesign.Container(event: copied)).count == 1)

        store.editFlow { $0.remove(step.id) }
        #expect(store.flowSelectedStep == nil)
        #expect(store.flowDesign.children(of: FlowDesign.Container(event: event)).isEmpty)
    }

    private func frame(_ id: String, in store: StudioWorkspaceStore) -> CGRect? {
        store.userFlow.screens.first { $0.id == id }?.frame
    }

    @Test func movedCardsStayPutAcrossSavingAndReopeningUntilTheLayoutIsReset() throws {
        let defaults = UserDefaults(suiteName: "flow-places-\(UUID().uuidString)")!
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("places-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StudioWorkspaceStore(defaults: defaults)
        store.loadBuiltInSample()
        let screen = plannedTrigger(in: store).screen
        let column = try #require(frame(screen, in: store))
        store.moveFlowScreen(screen, by: CGSize(width: 40, height: 300))
        #expect(frame(screen, in: store) == column.offsetBy(dx: 40, dy: 300))
        try store.saveMap(to: url)

        let reopened = StudioWorkspaceStore(defaults: defaults)
        reopened.openRecent(url)
        #expect(frame(screen, in: reopened)?.origin == CGPoint(x: column.minX + 40, y: column.minY + 300))
        reopened.resetFlowLayout()
        #expect(frame(screen, in: reopened)?.origin == column.origin)
        let again = StudioWorkspaceStore(defaults: defaults)
        again.openRecent(url)
        #expect(again.flowPositions.isEmpty)

        let other = StudioWorkspaceStore(defaults: defaults)
        store.moveFlowScreen(screen, by: CGSize(width: 1, height: 1))
        other.newEmptyMap()
        #expect(other.flowPositions.isEmpty)
    }

    @Test func libraryItemsAndPrefabsAreDroppedOnTheDiagram() throws {
        let store = freshStore()
        #expect(store.dropFlowLibraryItem("screen.blank", at: CGPoint(x: 700, y: 900)))
        let screen = try #require(store.flowSelectedScreen)
        let card = try #require(frame(screen, in: store))
        #expect(card.origin == CGPoint(x: 700, y: 900))
        let header = CGPoint(x: card.midX, y: card.minY + 10)

        #expect(!store.dropFlowLibraryItem("trigger.Button", at: CGPoint(x: 5_000, y: 5_000)))
        #expect(store.dropFlowLibraryItem("trigger.onAppear", at: header))
        let event = try #require(store.flowSelectedEvent)
        let row = try #require(store.userFlow.screens.first { $0.id == screen }?.events.first?.frame)
        #expect(store.dropFlowLibraryItem("logic.condition", at: CGPoint(x: row.midX, y: row.midY)))
        let condition = try #require(store.flowSelectedStep)
        #expect(store.flowDetailsTab == .actions)
        let step = try #require(store.userFlow.screens.first { $0.id == screen }?.events[0].steps.first?.frame)
        #expect(store.dropFlowLibraryItem("action.showAlert", at: CGPoint(x: step.midX, y: step.midY)))
        #expect(store.flowSelectedStep.flatMap { store.flowDesign.node($0)?.parent } == condition)
        #expect(store.dropFlowLibraryItem("trigger.onTimer", at: CGPoint(x: row.midX, y: row.midY)))
        #expect(store.flowDesign.events.first { $0.id == event }?.kind == "onTimer")

        store.saveFlowPrefab(of: event, named: "Check")
        store.saveFlowPrefab(of: screen, named: "Page")
        let prefabs = store.flowPrefabs.map { "prefab." + $0.id }
        #expect(store.dropFlowLibraryItem(prefabs[0], at: header))
        #expect(store.userFlow.screens.first { $0.id == screen }?.events.count == 2)
        #expect(store.dropFlowLibraryItem(prefabs[1], at: CGPoint(x: 1_200, y: 900)))
        #expect(store.flowSelectedScreen.flatMap { frame($0, in: store)?.origin } == CGPoint(x: 1_200, y: 900))
        // A click on a prefab of the library inserts it too.
        let count = store.userFlow.screens.count
        store.addFlowLibraryItem(prefabs[1], category: .screens)
        #expect(store.userFlow.screens.count == count + 1 && store.flowLibraryError == nil)
    }

    @Test func aScreenAddedWhereACardWasMovedIsPlacedBesideIt() throws {
        let store = freshStore()
        store.addFlowLibraryItem("screen.blank", category: .screens)
        let first = try #require(store.flowSelectedScreen)
        // Where the next one goes in its column.
        store.deselectFlow()
        store.addFlowLibraryItem("screen.blank", category: .screens)
        let second = try #require(store.flowSelectedScreen)
        let place = try #require(frame(second, in: store)?.origin)
        store.removeFlowItem(second)
        let start = try #require(frame(first, in: store)?.origin)
        store.moveFlowScreen(first, by: CGSize(width: place.x - start.x + 10, height: place.y - start.y + 10))
        store.deselectFlow()
        store.addFlowLibraryItem("screen.blank", category: .screens)
        let added = try #require(store.flowSelectedScreen)
        let card = try #require(frame(added, in: store))
        #expect(!store.userFlow.screens.contains { $0.id != added && $0.frame.intersects(card) })
        #expect(store.flowRevealedScreen == added)
    }

    @Test func theCommandsOnTheSelectionKeepSomethingSelected() throws {
        let store = freshStore()
        let (screen, event) = plannedTrigger(in: store)
        store.addFlowLibraryItem("logic.condition", category: .actions)
        let condition = try #require(store.flowSelectedStep)
        store.addFlowLibraryItem("action.showAlert", category: .actions)
        let alert = try #require(store.flowSelectedStep)
        #expect(store.flowDesign.node(alert)?.parent == condition)

        // What it hides cannot stay selected.
        store.toggleFlowItemCollapsed(condition)
        #expect(store.flowSelectionID == condition)
        store.toggleFlowItemCollapsed(condition)
        store.selectFlow(id: alert)
        store.duplicateFlowItem(alert)
        let copy = try #require(store.flowSelectedStep)
        #expect(copy != alert && store.flowDesign.node(copy)?.parent == condition)
        store.toggleFlowItemDisabled(copy)
        #expect(store.flowDesign.presentation(of: copy)?.disabled == true)
        #expect(store.answer(.rename(copy), with: "  ") != nil)
        #expect(store.answer(.rename(copy), with: "Warn") == nil && store.flowText(for: .rename(copy)) == "Warn")
        #expect(store.answer(.comment(copy), with: "why") == nil && store.flowText(for: .comment(copy)) == "why")

        // Deleting selects what held it: the condition, the trigger, the screen and then nothing.
        store.removeFlowItem(copy)
        #expect(store.flowSelectionID == condition)
        #expect(!store.canRemoveFlowItem(FlowDesign.elseID(of: condition)))
        store.removeFlowItem(condition)
        #expect(store.flowSelectionID == event)
        store.linkFlow(from: event, to: screen)
        #expect(store.flowSelectedStep.flatMap { store.flowDesign.action($0)?.target } == screen)
        store.removeFlowItem(event)
        #expect(store.flowSelectionID == screen)
        store.removeFlowItem(screen)
        #expect(store.flowSelectionID == nil)
    }

    /// A map of one screen of the code with one trigger, open in the Flow mode.
    private func storeWithCode() throws -> StudioWorkspaceStore {
        let map = """
        {"version": 1, "project": "Code",
         "nodeTypes": [{"id": "struct", "name": "Struct", "shape": "square", "symbol": "s.square"}, {"id": "event", "name": "UI Event", "shape": "diamond", "symbol": "hand.tap"}],
         "linkTypes": [{"dashed": false, "directed": true, "id": "contains", "name": "Contains"}],
         "nodes": [
          {"id": "struct:Login.swift:1:1", "name": "Login", "kind": "custom", "type": "struct", "path": "Login.swift", "line": 1,
           "inputs": [], "unresolvedCalls": [], "properties": {"inherits": ["View"]}},
          {"id": "event:Login.swift:3:5", "name": "onSubmit", "kind": "custom", "type": "event", "path": "Login.swift", "line": 3,
           "inputs": [], "unresolvedCalls": [], "properties": {"ui": ["onSubmit"]}}],
         "edges": [{"from": "struct:Login.swift:1:1", "to": "event:Login.swift:3:5", "kind": "connection", "type": "contains"}]}
        """
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("code-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try map.write(to: url, atomically: true, encoding: .utf8)
        let store = StudioWorkspaceStore(defaults: UserDefaults(suiteName: "flow-code-\(UUID().uuidString)")!)
        store.openRecent(url)
        #expect(store.lastError == nil)
        store.mode = .flow
        return store
    }

    @Test func whatIsInTheCodeCannotBeDeletedButTakesPlannedSteps() throws {
        let store = try storeWithCode()
        let event = try #require(store.userFlow.screens.first?.events.first)
        #expect(!event.isPlanned && !store.canRemoveFlowItem(event.id) && !store.isPlannedFlowInteraction(event.id))
        store.selectFlow(id: event.id)
        #expect(!store.canRenameFlowSelection)
        store.removeFlowItem(event.id)
        store.toggleFlowItemDisabled(event.id)
        #expect(store.flowSelectionID == event.id && store.flowDesign == FlowDesign())
        // A trigger dropped on one of the code goes beside it, and a step goes inside.
        let row = CGPoint(x: event.frame.midX, y: event.frame.midY)
        #expect(store.dropFlowLibraryItem("trigger.Button", at: row))
        #expect(store.userFlow.screens.first?.events.count == 2)
        #expect(store.dropFlowLibraryItem("action.showAlert", at: row))
        #expect(store.flowSelectedEvent == event.id && store.flowSelectedStep != nil)
        #expect(store.canRenameFlowSelection)
        store.mode = .global
        #expect(!store.canRenameFlowSelection)
    }

    @Test func quickAddOffersWhatTheSelectionCanHold() throws {
        let store = freshStore()
        func offered() -> Set<String> { Set(FlowLibrary.items.filter(store.offersFlowItem).map(\.id)) }
        #expect(offered().allSatisfy { $0.hasPrefix("screen.") } && !offered().isEmpty)
        let (screen, event) = plannedTrigger(in: store)
        store.selectFlow(screen: screen)
        #expect(offered().contains("trigger.Button") && offered().contains("logic.delay") && !offered().contains("screen.blank"))
        store.selectFlow(id: event)
        #expect(offered().contains("logic.delay") && !offered().contains("trigger.Button"))
    }

    @Test func prefabsAreRenamedToAFreeName() throws {
        let store = freshStore()
        let (screen, event) = plannedTrigger(in: store)
        store.saveFlowPrefab(of: screen, named: "One")
        store.saveFlowPrefab(of: event, named: "Two")
        let first = try #require(store.flowPrefabs.first)
        #expect(store.answer(.renamePrefab(first.id), with: "Two") != nil)
        #expect(store.answer(.renamePrefab(first.id), with: "Three") == nil)
        #expect(store.flowPrefabs.map(\.name) == ["Three", "Two"])
    }

    @Test func aTriggerOfTheCodeOpensInTree() throws {
        let store = try storeWithCode()
        let event = try #require(store.userFlow.screens.first?.events.first)
        store.openFlowEventInTree(event.id)
        #expect(store.mode == .tree && store.treeRootID == event.id && store.selectedNodeID == event.id)
        store.mode = .flow
        store.openFlowEventInTree("design:event:none")
        #expect(store.mode == .flow)
    }

    @Test func thePlannedFlowIsKeptWithTheMapFileAcrossReopening() throws {
        let defaults = UserDefaults(suiteName: "flow-kept-\(UUID().uuidString)")!
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("flow-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StudioWorkspaceStore(defaults: defaults)
        store.loadBuiltInSample()
        try store.saveMap(to: url)
        let (screen, event) = plannedTrigger(in: store)
        store.editFlow { $0.setStartScreen(screen); $0.rename(event, to: "Kept") }

        let reopened = StudioWorkspaceStore(defaults: defaults)
        reopened.openRecent(url)
        #expect(reopened.lastError == nil)
        #expect(reopened.flowDesign.startScreen == screen)
        #expect(reopened.flowDesign.events.first { $0.id == event }?.title == "Kept")
    }

    @Test func anUnsavedMapTakesItsPlannedFlowToItsFileWhenSaved() throws {
        let defaults = UserDefaults(suiteName: "flow-carried-\(UUID().uuidString)")!
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("carried-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StudioWorkspaceStore(defaults: defaults)
        store.loadBuiltInSample()
        let (_, event) = plannedTrigger(in: store)
        store.editFlow { $0.rename(event, to: "Carried") }
        try store.saveMap(to: url)

        let reopened = StudioWorkspaceStore(defaults: defaults)
        reopened.openRecent(url)
        #expect(reopened.flowDesign.events.first { $0.id == event }?.title == "Carried")
    }

    @Test func anotherUnsavedMapDoesNotInheritThePlannedFlow() throws {
        let defaults = UserDefaults(suiteName: "flow-apart-\(UUID().uuidString)")!
        let store = StudioWorkspaceStore(defaults: defaults)
        store.loadBuiltInSample()
        _ = plannedTrigger(in: store)
        #expect(!store.flowDesign.events.isEmpty)

        let other = StudioWorkspaceStore(defaults: defaults)
        other.newEmptyMap()
        #expect(other.flowDesign.events.isEmpty)
    }

    @Test func aPrefabSavedFromATriggerInsertsACopyInAnotherMap() throws {
        let defaults = UserDefaults(suiteName: "prefabs-\(UUID().uuidString)")!
        let store = StudioWorkspaceStore(defaults: defaults)
        store.loadBuiltInSample()
        let (_, event) = plannedTrigger(in: store)
        let alert = try #require(item { if case .action(.showAlert) = $0.content { return true } else { return false } })
        store.addFlowLibraryItem(alert.id, category: .actions)

        // A step is no prefab: with one selected nothing is saved in its place.
        #expect(store.flowSelectedStep != nil && store.flowPrefabSource == nil)
        store.saveFlowPrefab(named: "Alert me")
        #expect(store.flowPrefabs.isEmpty && store.flowLibraryError != nil)

        store.selectFlow(screen: try #require(store.flowSelectedScreen), event: event)
        store.saveFlowPrefab(named: "Alert me")
        #expect(store.flowPrefabs.map(\.name) == ["Alert me"])

        let other = StudioWorkspaceStore(defaults: defaults)
        other.loadBuiltInSample()
        // The demo map has no screens, so one is planned for the prefab to land on.
        other.addFlowLibraryItem(try #require(item { $0.screenTemplate != nil }).id, category: .screens)
        let host = try #require(other.userFlow.screens.first { FlowDesign.isPlanned($0.id) })
        other.selectFlow(screen: host.id)
        #expect(other.flowDesign.events.isEmpty)
        #expect(other.flowPrefabs.map(\.name) == ["Alert me"])
        other.insertFlowPrefab(try #require(store.flowPrefabs.first))
        let inserted = other.flowDesign.events
        #expect(inserted.count == 1)
        #expect(inserted.first?.title.hasPrefix("Button") == true)
        #expect(other.flowDesign.children(of: FlowDesign.Container(event: inserted[0].id)).count == 1)

        other.deleteFlowPrefab(named: "Alert me")
        #expect(other.flowPrefabs.isEmpty)
    }

    @Test func aSelectedScreenIsSavedAsAPrefabWithItsPlannedTriggers() throws {
        let store = freshStore()
        let (screen, _) = plannedTrigger(in: store)
        store.selectFlow(screen: screen)
        store.saveFlowPrefab(named: "Whole screen")
        let prefab = try #require(store.flowPrefabs.first)
        #expect(prefab.screenName != nil)
        #expect(prefab.events.count == store.flowDesign.events.filter { $0.screen == screen }.count)
    }

    @Test func stepsGoWhereTheSelectionIs() throws {
        let store = freshStore()
        let (screen, event) = plannedTrigger(in: store)
        let alert = try #require(item { if case .action(.showAlert) = $0.content { return true } else { return false } })
        let condition = try #require(item { if case .condition? = $0.stepContent { return true } else { return false } })
        let top = FlowDesign.Container(event: event)

        store.addFlowLibraryItem(condition.id, category: .actions)
        let outer = try #require(store.flowSelectedStep)
        // What was added is selected, so the next step goes into it, at any depth.
        store.addFlowLibraryItem(condition.id, category: .actions)
        let inner = try #require(store.flowSelectedStep)
        store.addFlowLibraryItem(alert.id, category: .actions)
        let deepest = try #require(store.flowSelectedStep)
        #expect(store.flowDesign.children(of: top).map(\.id) == [outer])
        #expect(store.flowDesign.node(inner)?.parent == outer)
        #expect(store.flowDesign.node(deepest)?.parent == inner)

        // An Else row takes steps too, and survives an edit of the flow.
        let elseRow = FlowDesign.secondaryID(of: outer, branch: .otherwise)
        store.selectFlow(screen: screen, event: event, step: elseRow)
        store.editFlow { $0.rename(event, to: "Renamed") }
        #expect(store.flowSelectedStep == elseRow)
        store.addFlowLibraryItem(alert.id, category: .actions)
        let otherwise = try #require(store.flowSelectedStep)
        #expect(store.flowDesign.children(of: .init(event: event, parent: outer, branch: .otherwise)).map(\.id) == [otherwise])

        let rows = store.flowDesign.outline(of: event)
        #expect(rows.map(\.id) == [outer, inner, deepest, FlowDesign.secondaryID(of: inner, branch: .otherwise), elseRow, otherwise])
        #expect(rows.map(\.depth) == [0, 1, 2, 1, 0, 1])

        // Quick Add puts a step right after the selected action; a screen alone gets a new trigger for it.
        store.selectFlow(screen: screen, event: event)
        store.addFlowLibraryItem(alert.id, category: .actions)
        let first = try #require(store.flowSelectedStep)
        store.selectFlow(screen: screen, event: event)
        store.addFlowLibraryItem(alert.id, category: .actions)
        let last = try #require(store.flowSelectedStep)
        store.selectFlow(screen: screen, event: event, step: first)
        store.addFlowLibraryItem(alert.id, category: .all, afterStep: true)
        let between = try #require(store.flowSelectedStep)
        #expect(store.flowDesign.children(of: top).map(\.id) == [outer, first, between, last])

        let events = store.flowDesign.events.count
        store.selectFlow(screen: screen)
        store.addFlowLibraryItem(alert.id, category: .actions)
        #expect(store.flowDesign.events.count == events + 1)
        #expect(store.flowSelectedEvent != event && store.flowSelectedStep != nil)
    }

    @Test func callArgumentsKeepTheirPlaces() {
        var call = FlowCallSettings()
        call.setArgument(1, "b")
        #expect(call.arguments == ["", "b"] && call.argument(0).isEmpty && call.argument(5).isEmpty)
        call.setArgument(0, "a")
        call.setArgument(1, "")
        #expect(call.arguments == ["a"])
        call.setArgument(0, "")
        #expect(call.arguments == nil)
    }

    @Test func deletingFromTheDetailsAsksFirst() throws {
        let store = freshStore()
        let node = try #require(store.nodes.first)
        store.selectedNodeID = node.id
        store.requestDeleteSelectedNode()
        #expect(store.isConfirmingDeletion && store.nodes.contains { $0.id == node.id })
        store.confirmDeleteSelectedNode()
        #expect(!store.nodes.contains { $0.id == node.id })
    }

    @Test func theAppDelegateHoldsTheWindowUntilTheEditsAreDealtWith() throws {
        let store = freshStore()
        let node = try #require(store.nodes.first)
        store.deleteNode(id: node.id)
        #expect(store.isEdited)
        let delegate = StudioAppDelegate()
        // SwiftUI's windows come with a delegate, which has to go on hearing about them.
        let existing = RecordingWindowDelegate()
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.delegate = existing
        delegate.bind(store)
        #expect(window.delegate !== existing)
        window.delegate?.windowDidMove?(Notification(name: NSWindow.didMoveNotification))
        #expect(existing.moves == 1)
        #expect(!(window.delegate?.windowShouldClose?(window) ?? true))
        #expect(store.isConfirmingReplacement)
        store.resolveReplacement(.cancel)
        #expect(!(window.delegate?.windowShouldClose?(window) ?? true))
        store.resolveReplacement(.discard)
        #expect((window.delegate?.windowShouldClose?(window) ?? true))
        #expect(delegate.applicationShouldTerminate(.shared) == .terminateNow)
    }
}

private final class RecordingWindowDelegate: NSObject, NSWindowDelegate {
    var moves = 0
    func windowDidMove(_ notification: Notification) { moves += 1 }
}
