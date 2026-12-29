// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct DatePickerView: View {
    @State private var date = Date()
    @State private var compactDate = Date()
    @State private var alarm = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A date picker with fields") {
                DatePicker("Birthday", selection: $date, displayedComponents: .date)
                    .datePickerStyle(.field)
                Text("Chosen: \(date.formatted(date: .long, time: .omitted))").foregroundColor(.secondary)
            }

            ControlExample("A graphical date picker") {
                DatePicker("Calendar", selection: $date, displayedComponents: .date)
                    .datePickerStyle(.graphical)
            }

            ControlExample("A compact date picker") {
                DatePicker("Reminder", selection: $compactDate, displayedComponents: .date)
                    .datePickerStyle(.compact)
                Text("Chosen: \(compactDate.formatted(date: .long, time: .omitted))").foregroundStyle(.secondary)
            }

            ControlExample("Date and time fields with steppers") {
                DatePicker("Schedule", selection: $alarm, displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.stepperField)
            }

            ControlExample("A time picker") {
                DatePicker("Alarm", selection: $alarm, displayedComponents: .hourAndMinute)
                Text("Chosen: \(alarm.formatted(date: .omitted, time: .shortened))").foregroundColor(.secondary)
            }
        }
    }
}
