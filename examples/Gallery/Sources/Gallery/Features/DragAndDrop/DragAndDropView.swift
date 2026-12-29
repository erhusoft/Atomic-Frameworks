// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct DragAndDropView: View {
    @State private var todo = ["Write the docs", "Fix the bug", "Ship it"]
    @State private var done: [String] = []
    @State private var overTodo = false
    @State private var overDone = false
    @State private var clicks = 0
    @State private var droppedFiles: [String] = []
    @State private var overOutside = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("Drag a card to the other column (Escape cancels)") {
                Text("Clicks on cards: \(clicks) (a click counts, a drag does not)").foregroundStyle(.secondary)
                HStack(alignment: .top, spacing: 12) {
                    column("To do", items: todo, highlighted: overTodo)
                        .dropDestination(for: String.self, action: { cards, _ in
                            for card in cards { done.removeAll { $0 == card }; if !todo.contains(card) { todo.append(card) } }
                            return true
                        }, isTargeted: { overTodo = $0 })
                    column("Done", items: done, highlighted: overDone)
                        .dropDestination(for: String.self, action: { cards, _ in
                            for card in cards { todo.removeAll { $0 == card }; if !done.contains(card) { done.append(card) } }
                            return true
                        }, isTargeted: { overDone = $0 })
                }
            }
            ControlExample("Drop files from outside the app (Finder...)") {
                VStack(spacing: 6) {
                    Text(droppedFiles.isEmpty ? "Drop here" : "Dropped")
                        .foregroundStyle(.secondary)
                    ForEach(droppedFiles, id: \.self) { name in Text(name) }
                }
                .frame(maxWidth: .infinity, minHeight: 90)
                .background(overOutside ? Color.accent.opacity(0.15) : Color.cardSecondary)
                .border(overOutside ? Color.accent : Color.cardStroke)
                .cornerRadius(8)
                .dropDestination(for: URL.self, action: { urls, _ in
                    droppedFiles = urls.map { $0.lastPathComponent }
                    return true
                }, isTargeted: { overOutside = $0 })
                Text("Text dragged from another program can be dropped on the columns above: it becomes a card.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func column(_ title: String, items: [String], highlighted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            ForEach(items, id: \.self) { item in
                Text(item)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.card)
                    .border(.cardStroke)
                    .cornerRadius(6)
                    .onTapGesture { clicks += 1 }
                    .draggable(item)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .background(highlighted ? Color.accent.opacity(0.15) : Color.cardSecondary)
        .border(highlighted ? Color.accent : Color.cardStroke)
        .cornerRadius(8)
    }
}
