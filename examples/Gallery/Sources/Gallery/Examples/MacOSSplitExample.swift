// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// A `NavigationSplitView` with a hidden title bar and macOS controls.
struct MacOSSplitExample: View {
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var folder = "Bandeja"

    private let folders = ["Bandeja", "Enviados", "Borradores", "Archivados", "Papelera"]
    private let senders = ["Ana Torres", "Luis Pérez", "Marta Ruiz", "Carlos Gil", "Sofía Lara", "Pablo Vega"]

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(folders, id: \.self) { name in
                    Text(name)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(name == folder ? Color.accent.opacity(0.16) : Color.clear)
                        .cornerRadius(7)
                        .onTapGesture { folder = name }
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 56)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(0..<30, id: \.self) { index in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(senders[index % senders.count]).font(.system(size: 14, weight: .semibold))
                            Text("\(folder) · mensaje \(index + 1)").foregroundColor(.secondary)
                        }
                        .padding(.vertical, 10).padding(.horizontal, 24)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Divider()
                    }
                }
                .padding(.top, 56)
            }
        }
        .preferredColorScheme(.light)
    }
}
