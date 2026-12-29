// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct InspectorView: View {
    @State private var isOpen = true
    @State private var name = "Untitled"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("An inspector is a panel to the right of a view") {
                Button(isOpen ? "Hide inspector" : "Show inspector") { isOpen.toggle() }
                HStack(spacing: 0) {
                    Text("The document \(name)").padding(12)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .inspector(isPresented: $isOpen) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Properties").font(.headline)
                        TextField("Name", text: $name)
                    }
                    .padding(12)
                }
                // The height is of the two together: the inspector takes what it is given.
                .frame(height: 140)
                .border(.cardStroke)
            }
        }
    }
}
