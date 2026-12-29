// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

private struct StackedLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            configuration.label.font(.caption).foregroundColor(.secondary)
            configuration.content
        }
    }
}

struct FormView: View {
    @State private var launchAtLogin = true
    @State private var theme = 0
    @State private var name = "Ada"
    @State private var notifications = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A Form with sections") {
                Form {
                    Section("General") {
                        Toggle("Open at login", isOn: $launchAtLogin)
                        LabeledContent("Version", value: "1.4")
                    }
                    Section("Appearance") {
                        Picker("Theme", selection: $theme) {
                            Text("Light").tag(0)
                            Text("Dark").tag(1)
                        }
                    }
                }
            }

            ControlExample("A grouped Form") {
                Form {
                    Section("Account") {
                        TextField("Name", text: $name)
                        Toggle("Notifications", isOn: $notifications)
                    }
                    Section("About") {
                        LabeledContent("Build", value: "2026.11")
                    }
                }
                .formStyle(.grouped)
            }
            ControlExample("A custom labeled content style") {
                VStack(alignment: .leading, spacing: 12) {
                    LabeledContent("Display name") { TextField("", text: $name) }
                    LabeledContent("Version", value: "1.4")
                }
                .labeledContentStyle(StackedLabeledContentStyle())
            }
        }
    }
}
