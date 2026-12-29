// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct SheetView: View {
    @State private var showsSheet = false
    @State private var name = ""
    @State private var dismissCount = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A sheet with its own content") {
                Button("Rename…") { showsSheet = true }
                    .sheet(isPresented: $showsSheet, onDismiss: { dismissCount += 1 }) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Rename").font(.title)
                            TextField("Name", text: $name)
                            Button("Done") { showsSheet = false }.buttonStyle(.borderedProminent)
                        }
                    }
                Text("Name: \(name.isEmpty ? "none" : name)").foregroundColor(.secondary)
                Text("Dismissed \(dismissCount) times").foregroundStyle(.secondary)
            }
        }
    }
}
