// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct GridDemo: View {
    @State private var name = "Ada Lovelace"
    @State private var email = "ada@example.com"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A Grid lines its columns up") {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                    GridRow {
                        Text("Name").foregroundStyle(.secondary)
                        TextField("Name", text: $name).frame(width: 200)
                    }
                    GridRow {
                        Text("Email address").foregroundStyle(.secondary)
                        TextField("Email", text: $email).frame(width: 200)
                    }
                }
            }

            ControlExample("Rows with several cells, and a row that spans") {
                Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 6) {
                    GridRow { Text("Item").font(.headline); Text("Qty").font(.headline); Text("Price").font(.headline) }
                    Divider()
                    ForEach(["Coffee", "Croissant", "Orange juice"], id: \.self) { item in
                        GridRow { Text(item); Text("\(item.count % 3 + 1)"); Text("$\(item.count)") }
                    }
                }
            }
        }
    }
}
