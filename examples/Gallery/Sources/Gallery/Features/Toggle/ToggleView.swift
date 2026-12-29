// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct ToggleView: View {
    @State private var agree = false
    @State private var wifi = true
    @State private var bold = true
    @State private var italic = false
    @State private var options = [
        Option(name: "Option 1", isSelected: false), Option(name: "Option 2", isSelected: true),
        Option(name: "Option 3", isSelected: false),
    ]
    @State private var isDisabled = false

    struct Option { var name: String; var isSelected: Bool }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A Toggle (a checkbox, as on macOS)") {
                Toggle("I agree to the terms", isOn: $agree).disabled(isDisabled)
                Text(agree ? "Agreed" : "Not agreed").foregroundStyle(.secondary)
            } options: {
                Text("Options").font(.headline)
                Toggle("Disable the toggle", isOn: $isDisabled)
            }

            ControlExample("A Toggle with the switch style") {
                Toggle("Wi-Fi", isOn: $wifi).toggleStyle(.switch)
                Text("Wi-Fi is \(wifi ? "on" : "off")").foregroundStyle(.secondary)
            }

            ControlExample("A Toggle with the button style") {
                HStack(spacing: 4) {
                    Toggle("Bold", isOn: $bold).toggleStyle(.button)
                    Toggle("Italic", isOn: $italic).toggleStyle(.button)
                }
            }

            ControlExample("A Toggle for several: it shows a dash when only some are on") {
                Toggle("Select all", sources: $options, isOn: \.isSelected)
                ForEach(options.indices, id: \.self) { index in
                    Toggle(options[index].name, isOn: Binding(
                        get: { options[index].isSelected }, set: { options[index].isSelected = $0 }
                    ))
                    .padding(.leading, 24)
                }
            }
        }
    }
}
