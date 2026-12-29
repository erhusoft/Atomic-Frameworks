// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

private struct OutlinedMenuStyle: MenuStyle {
    func makeBody(configuration: Configuration) -> some View {
        Menu(configuration).menuStyle(.button)
            .padding(6).border(.accent).cornerRadius(8)
    }
}

struct MenuView: View {
    @State private var last = "Nothing chosen yet"
    @State private var saved = 0
    @State private var selectedOption = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A Menu with commands, a divider and a destructive one") {
                Menu("Email") {
                    Button("Send") { last = "Send" }
                    Button("Reply") { last = "Reply" }
                    Divider()
                    Button("Delete", role: .destructive) { last = "Delete" }
                }
                Text("Last command: \(last)").foregroundColor(.secondary)
            }
            ControlExample("A Menu with a primary action") {
                Menu("Save") {
                    Button("Save as…") { last = "Save as" }
                    Button("Save a copy") { last = "Save a copy" }
                } primaryAction: { saved += 1 }
                Text("Saved \(saved) times").foregroundColor(.secondary)
            }
            ControlExample("Menu styles") {
                HStack(spacing: 16) {
                    Menu("Button") { Button("Choose") { last = "Button style" } }
                        .menuStyle(.button).buttonStyle(.bordered)
                    Menu("Borderless") { Button("Choose") { last = "Borderless style" } }
                        .menuStyle(.button).buttonStyle(.borderless)
                    Menu("Custom") { Button("Choose") { last = "Custom style" } }
                        .menuStyle(OutlinedMenuStyle())
                }
            }
            ControlExample("Menu indicator visibility") {
                HStack(spacing: 16) {
                    Menu("Hidden") { Button("Choose") { last = "Hidden indicator" } }
                    Menu("Visible") { Button("Choose") { last = "Visible indicator" } }
                        .menuIndicator(.visible)
                    Menu("Styled") { Button("Choose") { last = "Styled without indicator" } }
                        .menuStyle(.button)
                    Picker("Choice", selection: $selectedOption) {
                        Text("First").tag(1)
                        Text("Second").tag(2)
                    }
                }
                .menuIndicator(.hidden)
            }
            ControlExample("Borderless menu indicator") {
                HStack(spacing: 16) {
                    Menu("With indicator") { Button("Choose") { last = "Borderless with indicator" } }
                        .menuStyle(.borderlessButton)
                    Menu("Without indicator") { Button("Choose") { last = "Borderless without indicator" } }
                        .menuStyle(.borderlessButton).menuIndicator(.hidden)
                }
            }
            ControlExample("Menu ordering") {
                HStack(spacing: 16) {
                    orderedMenu("Fixed", order: .fixed)
                    orderedMenu("Automatic", order: .automatic)
                }
                Text("Context menu").padding(8).background(.cardSecondary)
                    .contextMenu {
                        Button("First") { last = "First context item" }
                        Button("Second") { last = "Second context item" }
                        Divider()
                        Button("Last") { last = "Last context item" }
                    }
                    .menuOrder(.fixed)
            }
        }
    }

    private func orderedMenu(_ title: String, order: MenuOrder) -> some View {
        Menu(title) {
            Button("First") { last = "First" }
            Button("Second") { last = "Second" }
            Divider()
            Button("Last") { last = "Last" }
        }
        .menuOrder(order)
    }
}
