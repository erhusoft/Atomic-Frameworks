// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// A month whose days can be chosen. `MultiDatePicker` is not in SwiftUI for macOS, so the gallery has its own.
struct MonthCalendar: View {
    @Binding var selection: Set<DateComponents>
    var first: Date?
    @State private var month = Date()

    private let calendar = Calendar.current

    init(selection: Binding<Set<DateComponents>>, from first: Date? = nil) {
        _selection = selection
        self.first = first
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Button { move(-1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year())).font(.headline)
                Spacer()
                Button { move(1) } label: { Image(systemName: "chevron.right") }
            }
            .buttonStyle(.borderless)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(30), spacing: 4), count: 7), spacing: 4) {
                ForEach(0..<7, id: \.self) { index in
                    Text(calendar.veryShortStandaloneWeekdaySymbols[(index + calendar.firstWeekday - 1) % 7])
                        .font(.caption).foregroundStyle(.secondary)
                }
                // The numbers of the blanks are negative, so they are not those of a day.
                ForEach(cells, id: \.self) { number in
                    if number > 0 { day(number) } else { Color.clear.frame(width: 30, height: 30) }
                }
            }
        }
        .padding(12)
        .frame(width: 262)
        .background(.cardSecondary)
        .cornerRadius(10)
    }

    private var start: Date { calendar.dateInterval(of: .month, for: month)?.start ?? month }

    private var cells: [Int] {
        let blanks = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        let days = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        return (0..<blanks).map { -$0 } + Array(1...days)
    }

    private func day(_ number: Int) -> some View {
        let date = calendar.date(byAdding: .day, value: number - 1, to: start) ?? start
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let isChosen = selection.contains(components)
        let isEnabled = first.map { date >= calendar.startOfDay(for: $0) } ?? true
        return Button {
            if isChosen { selection.remove(components) } else { selection.insert(components) }
        } label: {
            Text("\(number)")
                .foregroundColor(isChosen ? .white : .primary)
                .frame(width: 30, height: 30)
                .background(isChosen ? Color.accent : Color.clear)
                .clipShape(Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.35)
    }

    private func move(_ months: Int) {
        month = calendar.date(byAdding: .month, value: months, to: month) ?? month
    }
}
