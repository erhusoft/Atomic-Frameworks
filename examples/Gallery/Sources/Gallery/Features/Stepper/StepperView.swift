// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct StepperView: View {
    @State private var quantity = 3
    @State private var volume = 0.5
    @State private var page = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A Stepper over a whole number with bounds") {
                Stepper("Quantity", value: $quantity, in: 0...10)
                Text("Quantity: \(quantity)").foregroundStyle(.secondary)
            }

            ControlExample("A Stepper over a decimal number, in steps of 0.1") {
                Stepper("Volume", value: $volume, in: 0...1, step: 0.1)
                Text("Volume: \(Int((volume * 100).rounded())) %").foregroundStyle(.secondary)
            }

            ControlExample("A Stepper that runs your own closures") {
                Stepper("Page", onIncrement: { page += 1 }, onDecrement: { page = max(1, page - 1) })
                Text("Page \(page)").foregroundStyle(.secondary)
            }
        }
    }
}
