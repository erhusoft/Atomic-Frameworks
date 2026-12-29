// AppKit alone, in a file of its own: AtomicUI has its own types with some of these names.
import AppKit

/// Asks about unsaved changes before the window closes or the app quits, and quits once the window is gone.
@MainActor
final class StudioAppDelegate: NSObject, NSApplicationDelegate {
    private var store: StudioWorkspaceStore?
    /// Set once the user has dealt with the unsaved changes: closing the only window then also quits without asking.
    private var closingConfirmed = false
    private var guards: [WindowCloseGuard] = []

    func bind(_ store: StudioWorkspaceStore) {
        guard self.store == nil else { return }
        self.store = store
        if let path = CommandLine.arguments.dropFirst().first(where: { $0.hasSuffix(".json") }) {
            store.openRecent(URL(fileURLWithPath: path))
        }
        adoptWindows()
        // SwiftUI's own Close item would just close the window; "Close Map" in the File menu replaces it.
        removeDefaultCloseItem()
        DispatchQueue.main.async { [weak self] in
            self?.adoptWindows()
            self?.removeDefaultCloseItem()
        }
    }

    private func adoptWindows() {
        for window in NSApplication.shared.windows
        where window.styleMask.contains(.closable) && !(window is NSPanel) && !(window.delegate is WindowCloseGuard) {
            let closeGuard = WindowCloseGuard(wrapping: window.delegate) { [weak self] in self?.shouldClose($0) ?? true }
            guards.append(closeGuard)
            window.delegate = closeGuard
        }
    }

    private func removeDefaultCloseItem() {
        guard
            let fileMenu = NSApplication.shared.mainMenu?.items
                .first(where: { $0.submenu?.title == "File" })?.submenu
        else { return }
        for item in fileMenu.items where item.keyEquivalent == "w" && item.keyEquivalentModifierMask == .command {
            fileMenu.removeItem(item)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func shouldClose(_ sender: NSWindow) -> Bool {
        if closingConfirmed { return true }
        guard let store else { return true }
        store.performAfterConfirmingEdits { [weak self, weak sender] in
            self?.closingConfirmed = true
            // The question is still on the window at this point; it closes once that is gone.
            DispatchQueue.main.async { sender?.close() }
        }
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if closingConfirmed { return .terminateNow }
        guard let store else { return .terminateNow }
        store.performAfterConfirmingEdits { [weak self] in
            self?.closingConfirmed = true
            DispatchQueue.main.async { NSApplication.shared.terminate(nil) }
        }
        return .terminateCancel
    }
}

/// Answers whether a window may close and leaves everything else to the delegate it already had: SwiftUI gives its
/// windows one, and stops managing them without it.
@MainActor
private final class WindowCloseGuard: NSObject, NSWindowDelegate {
    private nonisolated(unsafe) let wrapped: (any NSWindowDelegate)?
    private let shouldClose: (NSWindow) -> Bool

    init(wrapping wrapped: (any NSWindowDelegate)?, shouldClose: @escaping (NSWindow) -> Bool) {
        self.wrapped = wrapped
        self.shouldClose = shouldClose
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        shouldClose(sender) && (wrapped?.windowShouldClose?(sender) ?? true)
    }

    nonisolated override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || wrapped?.responds(to: selector) == true
    }

    nonisolated override func forwardingTarget(for selector: Selector!) -> Any? {
        wrapped?.responds(to: selector) == true ? wrapped : super.forwardingTarget(for: selector)
    }
}
