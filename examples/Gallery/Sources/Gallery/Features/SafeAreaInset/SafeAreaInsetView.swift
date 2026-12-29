// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct SafeAreaInsetView: View {
    @State private var addedItems = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Project tasks").font(.title2).bold()
                Text("The bottom action stays visible while the list scrolls.").foregroundColor(.secondary)
                ForEach(1...24, id: \.self) { index in
                    HStack {
                        Image(systemName: "checkmark")
                        Text("Task \(index)")
                        Spacer()
                    }.padding(10).background(Color.secondary.opacity(0.08)).cornerRadius(8)
                }
            }.padding(16)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                Text(addedItems == 0 ? "24 tasks" : "24 tasks · \(addedItems) added").foregroundColor(.secondary)
                Spacer()
                Button("Add task") { addedItems += 1 }
            }
            .padding(12)
            .background(Color.windowBackground)
            .border(Color.separator)
        }
        // The gallery page already scrolls, so the demo is a bounded box: the inset stays at the bottom of it.
        .frame(height: 420)
        .border(Color.separator)
        .cornerRadius(8)
    }
}
