// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

private struct AccentGroupBoxStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            configuration.label.foregroundColor(.accent).bold()
            configuration.content
        }
        .padding(12)
        .background(Color.accent.opacity(0.08))
        .border(.accent)
        .cornerRadius(8)
    }
}

struct GroupBoxView: View {
    @State private var wifi = true
    @State private var bluetooth = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A GroupBox with a title") {
                GroupBox("Network") {
                    Toggle("Wi-Fi", isOn: $wifi)
                    Toggle("Bluetooth", isOn: $bluetooth)
                }
            }

            ControlExample("A GroupBox without a label") {
                GroupBox {
                    Text("Related content sits in a soft panel with a hairline border.")
                }
            }

            ControlExample("A GroupBox whose label is a view") {
                GroupBox {
                    Text("The label can be any view.")
                } label: {
                    Label("Settings", systemImage: "info.circle")
                }
            }
            ControlExample("A custom GroupBox style") {
                GroupBox("Connectivity") {
                    Toggle("Wi-Fi", isOn: $wifi)
                    Toggle("Bluetooth", isOn: $bluetooth)
                }
                .groupBoxStyle(AccentGroupBoxStyle())
            }
        }
    }
}
