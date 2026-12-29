// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct PopoverView: View {
    @State private var isOpen = false
    @State private var itemCount = 3
    @State private var status = "Cart has 3 items"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A popover with any content") {
                Button("Empty cart (\(itemCount) items)") { isOpen = true }
                    .disabled(itemCount == 0)
                    .popover(isPresented: $isOpen) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("All items will be removed. Do you want to continue?")
                            HStack {
                                Button("Cancel") { isOpen = false }
                                Button("Yes, empty my cart") {
                                    itemCount = 0
                                    status = "Cart emptied"
                                    isOpen = false
                                }
                            }
                        }
                    }
                Text(status).foregroundStyle(.secondary)
            }
        }
    }
}
