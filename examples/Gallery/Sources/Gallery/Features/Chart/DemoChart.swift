// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

#if USE_ATOMIC_UI
import AtomicChart
import AtomicUI
#else
import Charts
import SwiftUI
#endif

enum DemoChartKind { case stacked, line, fixedScale, area }

private struct Sale: Identifiable {
    let id: Int
    let month: String
    let units: Int
    let region: String
}

struct DemoChart: View {
    let kind: DemoChartKind

    private let sales = [
        Sale(id: 1, month: "Jan", units: 30, region: "North"), Sale(id: 2, month: "Feb", units: 55, region: "North"),
        Sale(id: 3, month: "Mar", units: 42, region: "North"), Sale(id: 4, month: "Jan", units: 20, region: "South"),
        Sale(id: 5, month: "Feb", units: 10, region: "South"), Sale(id: 6, month: "Mar", units: 25, region: "South"),
    ]
    private let trend: [(day: Int, score: Double)] = [(1, 3), (2, 5), (3, 4), (4, 8), (5, 7), (6, 11)]

    var body: some View {
        switch kind {
        case .stacked:
            Chart(sales) { sale in
                BarMark(x: .value("Month", sale.month), y: .value("Units", sale.units))
                    .foregroundStyle(by: .value("Region", sale.region))
            }
        case .line:
            Chart {
                ForEach(trend, id: \.day) { point in
                    LineMark(x: .value("Day", point.day), y: .value("Score", point.score))
                    PointMark(x: .value("Day", point.day), y: .value("Score", point.score))
                }
                RuleMark(y: .value("Target", 8.0)).foregroundStyle(.red)
            }
        case .fixedScale:
            Chart(sales) { sale in
                BarMark(x: .value("Month", sale.month), y: .value("Units", sale.units))
                    .foregroundStyle(by: .value("Region", sale.region))
            }
            .chartYScale(domain: 0...100)
            .chartLegend(.hidden)
        case .area:
            Chart {
                ForEach(trend, id: \.day) { point in
                    AreaMark(x: .value("Day", point.day), y: .value("Score", point.score))
                }
            }
        }
    }
}
