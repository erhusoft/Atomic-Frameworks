// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// A toolbar with macOS controls at the left end.
struct MacOSToolbarExample: View {
    @State private var query = ""
    @State private var showsGrid = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(showsGrid ? "Grid of items" : "List of items").font(.title2)
            Text("The toolbar shares the title bar with macOS window controls.")
                .foregroundColor(.secondary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button(action: {}, label: { Image(systemName: "chevron.left") }).buttonStyle(.borderless)
                Button(action: {}, label: { Image(systemName: "chevron.right") }).buttonStyle(.borderless)
            }
            ToolbarItem(placement: .navigation) {
                Button(action: {}, label: { Image(systemName: "plus") }).buttonStyle(.borderless)
            }
            ToolbarItem(placement: .navigation) {
                Button(action: {}, label: { Image(systemName: "trash") }).buttonStyle(.borderless)
            }
            ToolbarItem(placement: .navigation) {
                Button(action: {}, label: { Image(systemName: "folder") }).buttonStyle(.borderless)
            }
            ToolbarItem(placement: .navigation) { Divider().frame(height: 18) }
            ToolbarItemGroup(placement: .navigation) {
                Button(action: { showsGrid = false }, label: { Image(systemName: "list.bullet").padding(4) })
                    .buttonStyle(.borderless)
                    .background(showsGrid ? Color.clear : Color.accent.opacity(0.16)).cornerRadius(6)
                Button(action: { showsGrid = true }, label: { Image(systemName: "square.grid.2x2").padding(4) })
                    .buttonStyle(.borderless)
                    .background(showsGrid ? Color.accent.opacity(0.16) : Color.clear).cornerRadius(6)
            }
        }
        .searchable(text: $query, prompt: "Buscar")
        .preferredColorScheme(.light)
    }
}
