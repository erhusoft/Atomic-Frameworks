// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

private struct CardDisclosureGroupStyle: DisclosureGroupStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: { configuration.isExpanded.toggle() }) {
                HStack {
                    configuration.label
                    Spacer()
                    Text(configuration.isExpanded ? "Hide" : "Show").foregroundColor(.accent)
                }
            }.buttonStyle(.plain)
            if configuration.isExpanded { configuration.content }
        }
        .padding(12).background(.cardSecondary).border(.cardStroke).cornerRadius(8)
    }
}

struct DisclosureGroupView: View {
    @State private var isExpanded = false
    @State private var useCache = true
    @State private var showDetails = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A DisclosureGroup that pushes the content below it") {
                DisclosureGroup("Advanced settings", isExpanded: $isExpanded) {
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("Use cache", isOn: $useCache)
                        Toggle("Show details", isOn: $showDetails)
                    }
                }
                Text("This text moves down when the group opens.")
                Text("State: \(isExpanded ? "Expanded" : "Collapsed")").foregroundStyle(.secondary)
            }

            ControlExample("A DisclosureGroup that keeps its own state") {
                DisclosureGroup("More about this") { Text("Hidden until you open it.") }
            }
            ControlExample("A custom DisclosureGroup style") {
                DisclosureGroup {
                    Toggle("Use cache", isOn: $useCache)
                    Toggle("Show details", isOn: $showDetails)
                } label: {
                    Label("Connection options", systemImage: "info.circle")
                }
                .disclosureGroupStyle(CardDisclosureGroupStyle())
            }
        }
    }
}
