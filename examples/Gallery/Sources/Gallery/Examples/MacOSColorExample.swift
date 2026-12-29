// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// macOS controls over a background chosen by the application.
struct MacOSColorExample: View {
    @State private var query = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(0..<24, id: \.self) { index in
                    Text("Elemento \(index + 1)")
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.55))
                        .cornerRadius(10)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 56)
            .padding(.bottom, 24)
        }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button(action: {}, label: { Image(systemName: "chevron.left") }).buttonStyle(.borderless)
                Button(action: {}, label: { Image(systemName: "chevron.right") }).buttonStyle(.borderless)
            }
            ToolbarItem(placement: .navigation) {
                Button(action: {}, label: { Image(systemName: "plus") }).buttonStyle(.borderless)
            }
        }
        .searchable(text: $query, prompt: "Buscar")
        .background(Color(red: 0.55, green: 0.72, blue: 0.96))
        .preferredColorScheme(.light)
    }
}
