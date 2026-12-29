// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct TabViewView: View {
    @State private var selected = "Overview"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("Tabs with symbols and linked selection") {
                TabView(selection: $selected) {
                    tabPage("Overview", symbol: "house", message: "A summary of your workspace.")
                    tabPage("Activity", symbol: "clock", message: "Recent changes appear here.")
                    tabPage("Favorites", symbol: "star", message: "Your saved items appear here.")
                }
                .frame(height: 220)
                Text("Selected tab: \(selected)").foregroundStyle(.secondary)
            }

            ControlExample("Tabs with text labels") {
                TabView {
                    Text("First page content").tabItem { Text("First") }
                    Text("Second page content").tabItem { Text("Second") }
                }
                .frame(height: 160)
            }

            ControlExample("Tabs with a custom label view") {
                TabView {
                    Text("Search results").tabItem {
                        HStack(spacing: 4) {
                            Image(systemName: "magnifyingglass")
                            Text("Find")
                        }
                    }
                    Text("Saved items").tabItem { Image(systemName: "star") }
                }
                .frame(height: 160)
            }
        }
    }

    private func tabPage(_ title: String, symbol: String, message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).font(.title)
            Text(message).foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .tabItem { Label(title, systemImage: symbol) }
        .tag(title)
    }
}
