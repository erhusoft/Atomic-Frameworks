// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct ViewThatFitsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("ViewThatFits shows the first child that fits (resize the window)") {
                ViewThatFits {
                    HStack(spacing: 8) {
                        Text("Last synced 3 minutes ago, with 12 changes pending")
                        Button("Refresh") {}
                    }
                    HStack(spacing: 8) {
                        Text("Synced 3 min ago")
                        Button("Refresh") {}
                    }
                    Button("Refresh") {}
                }
            }
        }
    }
}
