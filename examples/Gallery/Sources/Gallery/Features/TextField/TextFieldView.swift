// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct TextFieldView: View {
    @State private var simpleText = ""
    @State private var name = ""
    @State private var limited = ""
    @State private var commandText = ""
    @State private var lastSubmitted = "Nothing submitted yet"
    @State private var disableField = false
    @State private var disabledText = "This field can be disabled"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A simple TextField") {
                TextField("Type something", text: $simpleText)
                Text("Value: \(simpleText.isEmpty ? "(empty)" : simpleText)").foregroundStyle(.secondary)
            }

            ControlExample("A TextField with a label above it") {
                Text("Enter your name:")
                TextField("Name", text: $name)
                Text("Name: \(name.isEmpty ? "(empty)" : name)").foregroundStyle(.secondary)
            }

            ControlExample("A TextField limited to 10 characters with onChange") {
                TextField("Up to ten", text: $limited)
                    .onChange(of: limited) { _, new in
                        if new.count > 10 { limited = String(new.prefix(10)) }
                    }
                Text("\(limited.count) of 10").foregroundStyle(.secondary)
            }

            ControlExample("Submit with Enter") {
                TextField("Type a command and press Enter", text: $commandText)
                    .onSubmit { lastSubmitted = commandText }
                Text("Last submitted: \(lastSubmitted)").foregroundStyle(.secondary)
            }

            ControlExample("A disabled TextField") {
                TextField("Toggle the option on the right", text: $disabledText).disabled(disableField)
            } options: {
                Text("Options").font(.headline)
                Toggle("Disable this field", isOn: $disableField)
            }
        }
    }
}
