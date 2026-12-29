// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

private struct SegmentedGaugeStyle: GaugeStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                configuration.label
                Spacer()
                if let current = configuration.currentValueLabel { current }
            }
            HStack(spacing: 4) {
                ForEach(0..<10, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Double(index) / 10 < configuration.value ? Color.accent : Color.cardStroke)
                        .frame(width: 18, height: 20)
                }
            }
        }
    }
}

struct GaugeView: View {
    @State private var speed = 130.0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A Gauge shows a value in a range") {
                Gauge(value: 0.62) { Text("Battery") }
            }

            ControlExample("A Gauge with value labels") {
                Gauge(value: speed, in: 0...200) {
                    Text("Speed")
                } currentValueLabel: {
                    Text("\(Int(speed)) km/h")
                } minimumValueLabel: {
                    Text("0")
                } maximumValueLabel: {
                    Text("200")
                }
            } options: {
                Text("Options").font(.headline)
                Button("Slower") { speed = max(0, speed - 20) }
                Button("Faster") { speed = min(200, speed + 20) }
            }
            ControlExample("Gauge styles") {
                Gauge(value: speed, in: 0...200) { Text("Linear capacity") } currentValueLabel: {
                    Text("\(Int(speed)) km/h")
                } minimumValueLabel: { Text("0") } maximumValueLabel: { Text("200") }
                .gaugeStyle(.linearCapacity)

                Gauge(value: speed, in: 0...200) { Text("Custom segments") } currentValueLabel: {
                    Text("\(Int(speed)) km/h")
                }
                .gaugeStyle(SegmentedGaugeStyle())
            }
            ControlExample("Gauge with hidden labels") {
                Gauge(value: speed, in: 0...200) { Text("Speed") } currentValueLabel: {
                    Text("\(Int(speed)) km/h")
                } minimumValueLabel: { Text("0") } maximumValueLabel: { Text("200") }
                .gaugeStyle(.linearCapacity)
                .labelsHidden()

                Gauge(value: speed, in: 0...200) { Text("Custom segments") } currentValueLabel: {
                    Text("\(Int(speed)) km/h")
                }
                .gaugeStyle(SegmentedGaugeStyle())
                .labelsHidden()
            }
        }
    }
}
