// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// The state that the commands of the menu bar share with the page: a command runs outside the view tree, so it cannot
/// reach the `@State` of the page.
final class CommandsProbe: ObservableObject {
    static let shared = CommandsProbe()
    @Published var count = 0
    @Published var last = "Nothing chosen yet"

    func hit(_ name: String) {
        count += 1
        last = name
    }

    func reset() {
        count = 0
        last = "Reset"
    }
}

struct CommandsView: View {
    @EnvironmentObject var probe: CommandsProbe

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("Commands of the menu bar, with their shortcuts (⌘G, ⇧⌘R, ⌘T)") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Actions performed: \(probe.count)")
                        .font(.title2.monospacedDigit())
                    Text("Last command: \(probe.last)").foregroundColor(.secondary)
                }
            }
            ControlExample("The same actions from buttons of the page") {
                HStack(spacing: 12) {
                    Button("Count") { probe.hit("Page button") }
                    Button("Reset") { probe.reset() }
                }
                Text("Press ⌘G (Ctrl+G on Windows) without touching the window: the count rises here.")
                    .foregroundColor(.secondary)
            }
            ControlExample("Typing does not run commands") {
                TextField("Type here", text: .constant(""))
                    .frame(maxWidth: 240)
                Text("The letter G alone types; only with the modifier does the command run.")
                    .foregroundColor(.secondary)
            }
        }
    }
}
