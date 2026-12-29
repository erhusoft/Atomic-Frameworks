// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct ProgressViewView: View {
    @State private var download = 0.62

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A ProgressView with a value is a bar") {
                ProgressView("Downloading", value: download)
                Text("\(Int((download * 100).rounded())) %").foregroundStyle(.secondary)
            } options: {
                Text("Options").font(.headline)
                Button("Less") { download = max(0, download - 0.1) }
                Button("More") { download = min(1, download + 0.1) }
            }

            ControlExample("A ProgressView with a total") {
                ProgressView(value: 32, total: 50)
            }

            ControlExample("A ProgressView without a value is a spinner") {
                ProgressView()
                ProgressView("Loading")
            }

            ControlExample("An indeterminate bar") {
                ProgressView().progressViewStyle(.linear)
            }
        }
    }
}
