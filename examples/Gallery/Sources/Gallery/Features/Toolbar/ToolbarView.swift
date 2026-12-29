// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct ToolbarView: View {
    @State private var count = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A toolbar with items at the left, the middle and the right") {
                Text("Items added: \(count)")
                    .frame(maxWidth: .infinity, minHeight: 80)
                    .toolbar {
                        ToolbarItem(placement: .navigation) { Button("Reset") { count = 0 } }
                        ToolbarItem(placement: .principal) { Text("Inbox") }
                        ToolbarItemGroup(placement: .primaryAction) {
                            Button("Add") { count += 1 }
                            Button("Add two") { count += 2 }
                        }
                    }
            }
        }
    }
}
