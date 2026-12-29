// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct ScrollViewReaderView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("ScrollViewReader scrolls to a view marked with id") {
                ScrollViewReader { proxy in
                    HStack(spacing: 8) {
                        Button("Row 1") { proxy.scrollTo(1, anchor: .top) }
                        Button("Row 25") { proxy.scrollTo(25, anchor: .top) }
                        Button("Row 50") { proxy.scrollTo(50, anchor: .bottom) }
                    }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(1..<51, id: \.self) { row in
                                Text("Row \(row)").padding(.vertical, 4).id(row)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: 150)
                }
            }
        }
    }
}
