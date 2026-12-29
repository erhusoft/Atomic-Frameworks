// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Combine
import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct LifecycleDemo: View {
    @State private var message = "Loading..."
    @State private var seconds = 0
    @State private var showsPanel = true
    @State private var hidden = 0
    @State private var timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("task runs in the background when the view appears") {
                HStack(spacing: 8) {
                    if message == "Loading..." { ProgressView() }
                    Text(message)
                }
                .task {
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    message = "Loaded after 2 seconds"
                }
            }

            ControlExample("onReceive listens to a publisher while the view is on screen") {
                Text("Seconds: \(seconds)")
                    .onReceive(timer) { _ in seconds += 1 }
            }

            ControlExample("onDisappear runs when the view leaves") {
                Button(showsPanel ? "Hide the panel" : "Show the panel") { showsPanel.toggle() }
                if showsPanel {
                    Text("A panel with onDisappear").padding(8).background(.card).cornerRadius(6)
                        .onDisappear { hidden += 1 }
                }
                Text("It has disappeared \(hidden) times").foregroundStyle(.secondary)
            }
        }
    }
}
