// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct MultiDatePickerDemo: View {
    @State private var days: Set<DateComponents> = []
    @State private var future: Set<DateComponents> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("Click days to choose them; click again to let go") {
                MonthCalendar(selection: $days)
                Text("\(days.count) days chosen").foregroundStyle(.secondary)
            }

            ControlExample("Only from today on") {
                MonthCalendar(selection: $future, from: Date())
                Text("\(future.count) days chosen").foregroundStyle(.secondary)
            }
        }
    }
}
