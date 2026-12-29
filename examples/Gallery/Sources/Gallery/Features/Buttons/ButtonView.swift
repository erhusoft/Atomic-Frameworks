// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// Button examples grouped by the visual variants currently of SwiftUI.
struct ButtonView: View {
    @State private var activations = 0
    @State private var disableStandard = false
    @State private var lastAction = "No button pressed yet"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("Interactive Example") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        Button("Primary Button") { record("Primary Button") }.tint(.blue)
                        Button("Secondary Button") { record("Secondary Button") }.buttonStyle(.bordered).tint(.secondary)
                        Button("Delete") { record("Delete") }.buttonStyle(.borderless).tint(.red)
                    }
                    HStack(spacing: 10) {
                        Button("Plain") { record("Plain") }.buttonStyle(.plain)
                        Button("Prominent") { record("Prominent") }.buttonStyle(.borderedProminent)
                        Button("Disabled") { record("Disabled") }.disabled(disableStandard)
                    }
                    Text("\(lastAction) (\(activations))").foregroundStyle(.secondary)
                }
            } options: {
                Text("Options").font(.headline)
                Toggle("Disable the last button", isOn: $disableStandard)
            }

            ControlExample("A standard button") {
                Button("Continue (\(activations))") { activations += 1 }.disabled(disableStandard)
            }

            ControlExample("Button styles") {
                HStack(spacing: 10) {
                    Button("Automatic") { record("Automatic") }
                    Button("Bordered") { record("Bordered") }.buttonStyle(.bordered)
                    Button("Borderless") { record("Borderless") }.buttonStyle(.borderless)
                    Button("Plain") { record("Plain") }.buttonStyle(.plain)
                    Button("Prominent") { record("Prominent") }.buttonStyle(.borderedProminent)
                }
            }

            ControlExample("Color variants with tint") {
                HStack(spacing: 10) {
                    Button("Success") { record("Success") }.tint(.green)
                    Button("Warning") { record("Warning") }.tint(.orange)
                    Button("Danger") { record("Danger") }.tint(.red)
                }
                .buttonStyle(.borderedProminent)
            }

            ControlExample("Disabled buttons") {
                HStack(spacing: 10) {
                    Button("Disabled standard") {}
                    Button("Disabled prominent") {}.buttonStyle(.borderedProminent)
                }
                .disabled(true)
            }
        }
    }

    private func record(_ action: String) {
        activations += 1
        lastAction = action
    }
}
