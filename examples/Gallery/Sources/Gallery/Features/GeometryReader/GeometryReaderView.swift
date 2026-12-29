// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct GeometryReaderView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("GeometryReader gives its content the size it was offered") {
                GeometryReader { proxy in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Offered \(Int(proxy.size.width)) × \(Int(proxy.size.height)) points")
                        Rectangle().fill(.accent)
                            .frame(width: proxy.size.width * 0.6, height: 14)
                        Text("The bar is 60% of the width").foregroundStyle(.secondary)
                    }
                }
                .frame(height: 90)
            }
        }
    }
}
