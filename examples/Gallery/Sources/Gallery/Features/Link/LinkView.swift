// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct LinkView: View {
    @State private var lastLink = "(none yet)"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A Link opens a web page with the system's browser") {
                Link("The Swift language", destination: URL(string: "https://www.swift.org")!)
            }

            ControlExample("A Link can open an email address") {
                Link(destination: URL(string: "mailto:hello@example.com")!) {
                    Label("Write to us", systemImage: "info.circle")
                }
            }

            ControlExample("openURL lets the app handle links itself") {
                Link("Handled by the app", destination: URL(string: "https://example.com/handled")!)
                    .environment(\.openURL, OpenURLAction { url in
                        lastLink = url.absoluteString
                        return .handled
                    })
                Text("Last link: \(lastLink)").foregroundStyle(.secondary)
            }
        }
    }
}
