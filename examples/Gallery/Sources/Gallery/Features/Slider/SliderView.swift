// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct SliderView: View {
    @State private var value = 50.0
    @State private var volume = 0.6
    @State private var stepped = 30.0
    @State private var disableSlider = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A Slider over a range") {
                Slider(value: $value, in: 0...100)
                    .frame(width: 280)
                    .disabled(disableSlider)
                Text("Value: \(Int(value))").foregroundStyle(.secondary)
            } options: {
                Toggle("Disable the slider", isOn: $disableSlider)
            }

            ControlExample("A Slider with a label above the track") {
                Slider(value: $value, in: 0...100) { Text("Amount") }
                    .frame(width: 280)
            }

            ControlExample("A Slider with icons at its ends") {
                Slider(value: $volume, in: 0...1) {
                    Text("Volume")
                } minimumValueLabel: {
                    Image(systemName: "speaker")
                } maximumValueLabel: {
                    Image(systemName: "speaker.wave.3")
                }
                .frame(width: 320)
                Text("Volume: \(Int((volume * 100).rounded())) %").foregroundStyle(.secondary)
            }

            ControlExample("A Slider that moves in steps of 10") {
                Slider(value: $stepped, in: 0...100, step: 10)
                    .frame(width: 280)
                Text("Value: \(Int(stepped))").foregroundStyle(.secondary)
            }
        }
    }
}
