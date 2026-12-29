// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicChart
import AtomicUI
#else
import Charts
import SwiftUI
#endif

struct ChartDemoView: View {
    @State private var selectedDay: Int?
    @State private var target = 8.0
    @State private var showPoints = true

    private let scores = [3.0, 5, 4, 8, 7, 11]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("Explore a live chart") {
                VStack(alignment: .leading, spacing: 12) {
                    Chart {
                        ForEach(scores.indices, id: \.self) { index in
                            LineMark(x: .value("Day", index + 1), y: .value("Score", scores[index]))
                            if showPoints || selectedDay == index + 1 {
                                PointMark(x: .value("Day", index + 1), y: .value("Score", scores[index]))
                            }
                        }
                        RuleMark(y: .value("Target", target)).foregroundStyle(.red)
                        if let selectedDay, scores.indices.contains(selectedDay - 1) {
                            RuleMark(x: .value("Selected day", selectedDay))
                                .foregroundStyle(.gray)
                        }
                    }
                    .chartXSelection(value: $selectedDay)
                    .chartYScale(domain: 0...15)
                    .frame(height: 240)

                    if let selectedDay, scores.indices.contains(selectedDay - 1) {
                        Text("Day \(selectedDay) · score \(scores[selectedDay - 1], specifier: "%.0f")")
                        Button("Clear selection") { self.selectedDay = nil }
                    } else {
                        Text("Click or drag across the chart to inspect a day.")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Target")
                        Slider(value: $target, in: 0...15, step: 1)
                        Text("\(target, specifier: "%.0f")")
                    }
                    Toggle("Show points", isOn: $showPoints)
                }
            }

            ControlExample("Bars stack by series") {
                DemoChart(kind: .stacked).frame(height: 200)
            }

            ControlExample("A line with points and a rule") {
                DemoChart(kind: .line).frame(height: 200)
            }

            ControlExample("A fixed scale, no legend") {
                DemoChart(kind: .fixedScale).frame(height: 160)
            }

            ControlExample("An area") {
                DemoChart(kind: .area).frame(height: 160)
            }
        }
    }
}
