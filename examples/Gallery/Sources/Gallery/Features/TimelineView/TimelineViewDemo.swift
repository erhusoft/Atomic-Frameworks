// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct TimelineViewDemo: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A clock that updates every second") {
                TimelineView(.periodic(from: Date(), by: 1)) { context in
                    let parts = Calendar.current.dateComponents([.hour, .minute, .second], from: context.date)
                    Text(String(format: "%02d:%02d:%02d", parts.hour ?? 0, parts.minute ?? 0, parts.second ?? 0))
                        .font(.system(size: 28, weight: .semibold))
                }
            }

            ControlExample("An animation driven by the date") {
                TimelineView(.animation) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    let fraction = (sin(t * 2) + 1) / 2
                    ProgressView(value: fraction, total: 1)
                }
            }
        }
    }
}
