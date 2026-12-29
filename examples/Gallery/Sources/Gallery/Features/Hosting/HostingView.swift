// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
import AppKit
#endif

#if USE_ATOMIC_UI && os(Windows)
typealias MenuPoint = AtomicKit.NSPoint
#else
typealias MenuPoint = NSPoint
#endif

/// The controller of the example, made once: changing `rootView` from outside has to reach the view it hosts.
final class ProbeController {
    static let shared = ProbeController()
    let controller = NSHostingController(rootView: Text("Controller count: 0").font(.headline))
}

struct HostingControllerProbe: NSViewRepresentable {
    let controller: NSHostingController<Text>
    let count: Int

    func makeNSView(context: Context) -> NSView { controller.view }

    func updateNSView(_ view: NSView, context: Context) {
        controller.rootView = Text("Controller count: \(count)").font(.headline)
    }
}

struct HostingView: View {
    @State private var controllerCount = 0
    @State private var chosen = "Nothing chosen yet"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("An NSHostingController whose rootView changes from outside") {
                HostingControllerProbe(controller: ProbeController.shared.controller, count: controllerCount)
                    .frame(width: 300, height: 60)
                Button("Change the rootView") { controllerCount += 1 }
                Text("The number inside follows the state of SwiftUI.").foregroundColor(.secondary)
            }
            ControlExample("An NSHostingMenu whose items come from views") {
                Button("Show the menu") { showMenu() }
                Text("Chosen: \(chosen)").foregroundColor(.secondary)
            }
        }
    }

    private var menuContent: some View {
        VStack {
            Button("First") { chosen = "First" }
            Button("Second") { chosen = "Second" }
            Button("Reset") { chosen = "Nothing chosen yet" }
        }
    }

    private func showMenu() {
        let menu = NSHostingMenu(rootView: AnyView(menuContent))
        #if os(Windows)
        if let window = NSApplication.shared.keyWindow {
            WindowsMenu.popUp(menu.items, at: window.mouseLocationOutsideOfEventStream, in: window)
        }
        #else
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        #endif
    }
}
