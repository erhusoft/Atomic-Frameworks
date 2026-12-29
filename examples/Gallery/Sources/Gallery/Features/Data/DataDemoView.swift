// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicData
import AtomicUI
#else
import SwiftData
import SwiftUI
#endif

@Model
final class GalleryTag {
    @Attribute(.unique) var name: String
    var tasks: [GalleryTask] = []

    init(name: String) {
        self.name = name
    }
}

@Model
final class GalleryTask {
    @Attribute(.preserveValueOnDeletion) var title: String
    var done: Bool = false
    var createdAt: Date = Date()
    @Relationship(deleteRule: .nullify, inverse: \GalleryTag.tasks) var tags: [GalleryTag] = []

    init(title: String, done: Bool = false, tags: [GalleryTag] = []) {
        self.title = title
        self.done = done
        self.tags = tags
    }
}

/// Keeps the demo in its own on-disk store across app launches.
@MainActor
private enum GalleryDataStore {
    static let shared: ModelContainer = {
        do {
            let container = try ModelContainer(
                for: GalleryTask.self, GalleryTag.self,
                configurations: ModelConfiguration("GalleryDataDemo", isStoredInMemoryOnly: false)
            )
            let ctx = container.mainContext
            if try !ctx.fetch(FetchDescriptor<GalleryTag>()).isEmpty {
                ctx.undoManager = UndoManager()
                ctx.author = "gallery-user"
                return container
            }
            ctx.author = "gallery-seed"
            let ui = GalleryTag(name: "UI")
            let data = GalleryTag(name: "Data")
            let urgent = GalleryTag(name: "Urgent")
            ctx.insert(ui)
            ctx.insert(data)
            ctx.insert(urgent)

            ctx.insert(GalleryTask(title: "Inspect @Query live refresh", done: false, tags: [ui, data]))
            ctx.insert(GalleryTask(title: "Test many-to-many tags", done: false, tags: [data]))
            ctx.insert(GalleryTask(title: "Verify SQLite history log", done: true, tags: [data, urgent]))
            try ctx.save()

            ctx.undoManager = UndoManager()
            ctx.author = "gallery-user"
            return container
        } catch {
            fatalError("Gallery Data demo failed to initialize container: \(error)")
        }
    }()
}

struct DataDemoView: View {
    var body: some View {
        DataDemoContent()
            .modelContainer(GalleryDataStore.shared)
    }
}

private struct DataDemoContent: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \GalleryTask.createdAt, order: .reverse) private var tasks: [GalleryTask]
    @Query(sort: \GalleryTag.name) private var tags: [GalleryTag]

    @State private var draftTitle = ""
    @State private var selectedTag = "Data"
    @State private var onlyOpen = false
    @State private var historyLines: [String] = []
    @State private var statusMessage = ""

    private var visibleTasks: [GalleryTask] {
        onlyOpen ? tasks.filter { !$0.done } : tasks
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("@Model + @Query with many-to-many tags") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        TextField("New task title", text: $draftTitle)
                        Picker("Tag", selection: $selectedTag) {
                            Text("UI").tag("UI")
                            Text("Data").tag("Data")
                            Text("Urgent").tag("Urgent")
                        }
                        .frame(width: 120)
                        Button("Add") { addTask() }
                            .buttonStyle(.borderedProminent)
                    }

                    HStack(spacing: 12) {
                        Toggle("Only open", isOn: $onlyOpen)
                        Spacer()
                        Text("\(tasks.count) tasks · \(tasks.filter { !$0.done }.count) open · \(tags.count) tags")
                            .foregroundStyle(.secondary)
                    }

                    List {
                        ForEach(visibleTasks) { task in
                            HStack(spacing: 10) {
                                Toggle(task.title, isOn: Binding(
                                    get: { task.done },
                                    set: { newValue in
                                        task.done = newValue
                                        saveChanges()
                                    }
                                ))
                                Spacer()
                                ForEach(task.tags.sorted { $0.name < $1.name }) { tag in
                                    Text(tag.name)
                                        .font(.caption)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.accentColor.opacity(0.16))
                                        .clipShape(Capsule())
                                }
                                Button("Delete") {
                                    context.delete(task)
                                    saveChanges()
                                }
                            }
                            .padding(.vertical, 3)
                        }
                    }
                    .frame(height: 240)
                }
            }

            ControlExample("Undo / Redo (ModelContext.undoManager)") {
                HStack(spacing: 10) {
                    Button("Undo") {
                        context.undoManager?.undo()
                        saveChanges()
                    }
                    Button("Redo") {
                        context.undoManager?.redo()
                        saveChanges()
                    }
                    Button("Add sample") {
                        let sampleTag = tags.first { $0.name == selectedTag }
                        let task = GalleryTask(
                            title: "Sample task #\(tasks.count + 1)",
                            tags: sampleTag.map { [$0] } ?? []
                        )
                        context.insert(task)
                        saveChanges()
                    }
                    Spacer()
                    if !statusMessage.isEmpty {
                        Text(statusMessage).foregroundStyle(.secondary)
                    }
                }
            }

            ControlExample("Persistent History API (fetchHistory / deleteHistory)") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        Button("Refresh history") { refreshHistory() }
                        Button("Clear history") {
                            try? context.deleteHistory(HistoryDescriptor<DefaultHistoryTransaction>())
                            refreshHistory()
                        }
                        Spacer()
                        Text("\(historyLines.count) transactions")
                            .foregroundStyle(.secondary)
                    }
                    if historyLines.isEmpty {
                        Text("No history transactions recorded yet.")
                            .foregroundStyle(.secondary)
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(historyLines.suffix(6).reversed().enumerated()), id: \.offset) { _, line in
                                Text(line)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .onAppear { refreshHistory() }
    }

    private func addTask() {
        let trimmed = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let matchedTag = tags.first { $0.name == selectedTag }
        let task = GalleryTask(title: trimmed, tags: matchedTag.map { [$0] } ?? [])
        context.insert(task)
        if saveChanges() { draftTitle = "" }
    }

    @discardableResult
    private func saveChanges() -> Bool {
        do {
            try context.save()
            statusMessage = "Saved to disk"
            refreshHistory()
            return true
        } catch {
            statusMessage = "Save failed: \(error.localizedDescription)"
            return false
        }
    }

    private func refreshHistory() {
        let txs = (try? context.fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>())) ?? []
        historyLines = txs.map { tx in
            let author = tx.author ?? "anonymous"
            return "tx #\(tx.transactionIdentifier) · \(author) · \(tx.changes.count) change(s)"
        }
    }
}
