// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct ContextMenuView: View {
    @State private var notes = ["Buy milk", "Call the bank", "Water the plants"]
    @State private var lastCommand = "(secondary-click a note)"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A contextMenu opens with a secondary click") {
                Text("Secondary-click me")
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.card)
                    .border(.cardStroke)
                    .cornerRadius(6)
                    .contextMenu {
                        Button("Copy") { lastCommand = "Copy" }
                        Button("Duplicate") { lastCommand = "Duplicate" }
                        Divider()
                        Button("Delete", role: .destructive) { lastCommand = "Delete" }
                    }
                Text("Last command: \(lastCommand)").foregroundStyle(.secondary)
            }

            ControlExample("Each row of a list can have its own menu") {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(notes, id: \.self) { note in
                        Text(note)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.card)
                            .border(.cardStroke)
                            .cornerRadius(6)
                            .contextMenu {
                                Button("Delete \"\(note)\"", role: .destructive) { notes.removeAll { $0 == note } }
                            }
                    }
                }
                Text("\(notes.count) notes").foregroundStyle(.secondary)
            }
        }
    }
}
