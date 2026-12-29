import AppKit
import Testing
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif
@testable import GraphViewStudioUI

extension HostedCanvasTests {
    /// The shortcuts of the diagram, sent to its window the way AppKit sends them to the active one: before the main menu.
    @MainActor @Suite(.serialized)
    struct FlowShortcutTests {
        private func host(_ store: StudioWorkspaceStore) -> HostedCanvas {
            let canvas = HostedCanvas(FlowCanvasView(store: store), in: NSWindow(
                contentRect: NSRect(origin: .zero, size: HostedCanvas.size), styleMask: [.titled], backing: .buffered, defer: false))
            canvas.settle()
            return canvas
        }

        private func press(_ key: String, _ modifiers: NSEvent.ModifierFlags, code: UInt16, in canvas: HostedCanvas) throws -> Bool {
            let window = canvas.window
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: window.windowNumber, context: nil,
                characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: code))
            let taken = window.performKeyEquivalent(with: event)
            canvas.settle()
            return taken
        }

        @Test func theBarOfTheSelectionTakesItsShortcuts() throws {
            let store = StudioWorkspaceStore(defaults: UserDefaults(suiteName: "flow-keys-\(UUID().uuidString)")!)
            store.newEmptyMap()
            store.mode = .flow
            let dropped = store.dropFlowLibraryItem("screen.blank", at: CGPoint(x: 200, y: 200))
            #expect(dropped)
            let screen = try #require(store.flowSelectedScreen)
            store.editFlow { _ = $0.addEvent(to: screen, title: "Go", kind: "Button") }
            let event = try #require(store.userFlow.screens.first?.events.first?.id)
            store.selectFlow(id: event)
            let canvas = host(store)
            defer { canvas.close() }

            let renames = try press("r", .command, code: 15, in: canvas)
            #expect(renames)
            guard case .flowText(let prompt)? = store.activeSheet else {
                Issue.record("⌘R did not ask for a name")
                return
            }
            #expect(prompt == .rename(event))
            store.activeSheet = nil
            canvas.settle()

            let duplicates = try press("d", .command, code: 2, in: canvas)
            #expect(duplicates)
            #expect(store.userFlow.screens.first?.events.count == 2)
        }

        @Test func whatIsAddedFromTheLibraryIsEditedWithTheKeys() throws {
            let store = StudioWorkspaceStore(defaults: UserDefaults(suiteName: "flow-focus-\(UUID().uuidString)")!)
            store.newEmptyMap()
            store.mode = .flow
            store.addFlowLibraryItem("screen.blank", category: .screens)
            let canvas = host(store)
            defer { canvas.close() }
            let window = canvas.window
            store.addFlowLibraryItem("trigger.Button", category: .triggers)
            canvas.settle()
            #expect(store.userFlow.screens.first?.events.count == 1)

            let delete = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
                characters: "\u{7f}", charactersIgnoringModifiers: "\u{7f}", isARepeat: false, keyCode: 51))
            window.sendEvent(delete)
            canvas.settle()
            #expect(store.userFlow.screens.first?.events.isEmpty == true)
        }
    }
}
