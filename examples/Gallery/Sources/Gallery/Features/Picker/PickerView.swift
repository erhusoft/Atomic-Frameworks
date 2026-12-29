// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct PickerView: View {
    @State private var color = "Blue"
    @State private var size = 2
    @State private var alignment = "Left"
    @State private var option = "Option 1"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A Picker (a menu, the default)") {
                Picker("Colors", selection: $color) {
                    Text("Blue").tag("Blue")
                    Text("Green").tag("Green")
                    Text("Red").tag("Red")
                    Text("Yellow").tag("Yellow")
                }
                Text("Selected color: \(color)").foregroundStyle(.secondary)
            }

            ControlExample("A Picker with the radio group style") {
                Picker("Options", selection: $option) {
                    ForEach(["Option 1", "Option 2", "Option 3"], id: \.self) { Text($0) }
                }
                .pickerStyle(.radioGroup)
                Text("Selected: \(option)").foregroundStyle(.secondary)
            }

            ControlExample("A Picker with the segmented style") {
                Picker("Alignment", selection: $alignment) {
                    Text("Left").tag("Left")
                    Text("Center").tag("Center")
                    Text("Right").tag("Right")
                }
                .pickerStyle(.segmented)
                Text("Showing \(alignment)").foregroundStyle(.secondary)
            }

            ControlExample("A Picker over numbers") {
                Picker("Size", selection: $size) {
                    Text("Small").tag(1)
                    Text("Medium").tag(2)
                    Text("Large").tag(3)
                }
                Text("Selected size: \(size)").foregroundStyle(.secondary)
            }
        }
    }
}
