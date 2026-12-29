// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// The `.automatic` toolbar style with the items of a macOS sample: the toolbar and the title share one bar. Open it
/// with `openWindow(id: "example-automatic")`.
struct AutomaticToolbarExample: View {
    var body: some View {
        VStack(alignment: .center, spacing: 4) {
            Image(systemName: "globe").foregroundColor(.accent)
            Text("Hello, world!")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .toolbar {
            ToolbarItemGroup(placement: .automatic) {
                Image(systemName: "star")
                Text("You're a superstar")
            }
            ToolbarItemGroup(placement: .automatic) {
                Menu(content: {
                    Button("Sub item 1") { }
                    Button("Sub item 2") { }
                }, label: { Label("Actions", systemImage: "ellipsis") })
            }
        }
    }
}
