// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// Opens the toolbar style comparison windows: normal windows and `NavigationSplitView` windows in every
/// `windowToolbarStyle(_:)` variant.
struct WindowView: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("Normal window — Toolbar styles") {
                Button("Automatic") { openWindow(id: "normal-automatic") }
                Button("Unified") { openWindow(id: "normal-unified") }
                Button("Unified, no title") { openWindow(id: "normal-unified-no-title") }
                Button("Unified compact") { openWindow(id: "normal-compact") }
                Button("Unified compact, no title") { openWindow(id: "normal-compact-no-title") }
                Button("Expanded") { openWindow(id: "normal-expanded") }
            }
            ControlExample("NavigationSplitView — Toolbar styles") {
                Button("Automatic") { openWindow(id: "split-automatic") }
                Button("Unified") { openWindow(id: "split-unified") }
                Button("Unified, no title") { openWindow(id: "split-unified-no-title") }
                Button("Unified compact") { openWindow(id: "split-compact") }
                Button("Unified compact, no title") { openWindow(id: "split-compact-no-title") }
                Button("Expanded") { openWindow(id: "split-expanded") }
            }
        }
    }
}
