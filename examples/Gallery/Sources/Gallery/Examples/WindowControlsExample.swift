// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// A window with a hidden title bar and its content under the window controls.
struct WindowControlsExample: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .bottomLeading) {
                    Rectangle().fill(Color.blue).frame(maxWidth: .infinity, minHeight: 130, maxHeight: 130)
                    Text("Hidden title bar").font(.title).foregroundColor(.white).padding(20)
                }
                ForEach(1...40, id: \.self) { index in
                    HStack {
                        Text("Row \(index)")
                        Spacer()
                        Text("Scroll the content under the hidden title bar").foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    Divider()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
