// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct ContainerListView: View {
    @State private var selectedRow: Int? = nil
    @State private var selectedPlainRow: Int? = 1
    @State private var selectedInsetRow: Int? = 1
    @State private var selectedHierarchyRow: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A List with a selected row") {
                VStack(alignment: .leading, spacing: 8) {
                    List(selection: $selectedRow) {
                        ForEach(1...12, id: \.self) { row in
                            Text("Row \(row)")
                        }
                    }
                    .frame(height: 160)
                    Text(selectedRow.map { "Selected row: \($0)" } ?? "Select a row")
                        .foregroundColor(.secondary)
                }
            }

            ControlExample("List style: plain") {
                List(selection: $selectedPlainRow) {
                    ForEach(1...8, id: \.self) { row in Text("Plain row \(row)") }
                }
                .listStyle(.plain)
                .frame(height: 132)
            }

            ControlExample("List style: inset") {
                List(selection: $selectedInsetRow) {
                    ForEach(1...8, id: \.self) { row in Text("Inset row \(row)") }
                }
                .listStyle(.inset)
                .frame(height: 132)
            }

            ControlExample("A List: scroll with the wheel, Tab to a row, then use the arrows") {
                List {
                    ForEach(1...24, id: \.self) { row in ContainerScrollingRow(number: row) }
                }
                .frame(height: 220)
            }

            ControlExample("List: virtualize 10,000 indexed rows") {
                List {
                    ForEach(1...10_000, id: \.self) { row in
                        Text("Record \(row)")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(height: 220)
            }

            ControlExample("Hierarchical List: expand rows in a long tree") {
                VStack(alignment: .leading, spacing: 8) {
                    List(Self.hierarchicalItems, children: \.children, selection: $selectedHierarchyRow) { item in
                        Text(item.title)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .tag("tree-row-\(item.id)")
                    }
                    .frame(height: 220)
                    Text(selectedHierarchyRow.map { "Selected tag: \($0)" } ?? "Select a tree row")
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    private static var hierarchicalItems: [ContainerTreeItem] {
        (0..<500).map { group in
            ContainerTreeItem(
                id: group,
                title: "Group \(group + 1)",
                children: (0..<4).map { child in
                    ContainerTreeItem(id: group * 10 + child + 1,
                                      title: "Item \(group + 1).\(child + 1)",
                                      children: nil)
                }
            )
        }
    }
}

struct ContainerScrollView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A second, independent ScrollView") {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(1...12, id: \.self) { item in
                            Text("Scrollable content item \(item)")
                        }
                    }
                }
                .frame(height: 140)
            }
            ControlExample("A horizontal ScrollView: Shift + wheel, or drag the bar") {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(1...20, id: \.self) { item in
                            Text("Card \(item)")
                                .frame(width: 120, height: 72)
                                // A quiet fill that stands out from the example tile, which is already `.card`.
                                .background(Color.secondary.opacity(0.15))
                                .cornerRadius(8)
                        }
                    }
                }
                .frame(height: 90)
            }
            ControlExample("A ScrollView on both axes: wheel scrolls down, Shift + wheel across") {
                ScrollView([.horizontal, .vertical]) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(1...12, id: \.self) { row in
                            HStack(spacing: 8) {
                                ForEach(1...12, id: \.self) { column in
                                    Text("\(row),\(column)")
                                        .frame(width: 80, height: 40)
                                        .background(.card)
                                        .cornerRadius(8)
                                }
                            }
                        }
                    }
                }
                .frame(height: 200)
            }
        }
    }
}

struct ContainerLazyVStackView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("LazyVStack: create rows as they approach the viewport") {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(0..<100, id: \.self) { item in
                            HStack {
                                Text("Vertical item \(item + 1)")
                                Spacer()
                                Text("Lazy row").foregroundColor(.secondary)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.card)
                            .cornerRadius(8)
                        }
                    }
                    .padding(8)
                }
                .frame(height: 300)
            }
        }
    }
}

struct ContainerLazyHStackView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("LazyHStack: scroll through 100 items") {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 8) {
                        ForEach(0..<100, id: \.self) { item in
                            ContainerGridDemoCell(number: item)
                        }
                    }
                    .padding(8)
                }
                .frame(height: 100)
            }
        }
    }
}

struct ContainerLazyVGridView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("LazyVGrid: scroll through 120 cells") {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 112))], spacing: 8) {
                        Text("Featured").font(.headline)
                        ForEach(0..<40, id: \.self) { item in
                            ContainerGridDemoCell(number: item)
                        }.padding(.vertical, 2)
                        Text("More").font(.headline)
                        ForEach(40..<120, id: \.self) { item in
                            ContainerGridDemoCell(number: item)
                        }
                    }
                    .padding(8)
                }
                .frame(height: 220)
            }

            ControlExample("LazyVGrid sections") {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 112))], spacing: 8,
                              pinnedViews: [.sectionHeaders, .sectionFooters]) {
                        Section {
                            ForEach(0..<18, id: \.self) { item in
                                ContainerGridDemoCell(number: item)
                            }
                        } header: {
                            Text("Favorites")
                        } footer: {
                            Text("End of favorites")
                        }
                        Section("More items") {
                            ForEach(18..<72, id: \.self) { item in
                                ContainerGridDemoCell(number: item)
                            }
                        }
                    }
                    .padding(8)
                }
                .frame(height: 220)
            }
        }
    }
}

struct ContainerLazyHGridView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("LazyHGrid: scroll through 120 cells") {
                ScrollView(.horizontal) {
                    LazyHGrid(rows: [GridItem(.fixed(58)), GridItem(.fixed(58)), GridItem(.fixed(58))], spacing: 8) {
                        ForEach(0..<120, id: \.self) { item in
                            ContainerGridDemoCell(number: item)
                        }.padding(.vertical, 2)
                    }
                    .padding(8)
                }
                .frame(height: 220)
            }
        }
    }
}

private struct ContainerGridDemoCell: View {
    let number: Int

    var body: some View {
        Text("Cell \(number)")
            .frame(width: 112, height: 58)
            .background(.card)
            .cornerRadius(8)
    }
}

private struct ContainerScrollingRow: View {
    let number: Int
    @State private var likes = 0

    var body: some View {
        HStack(spacing: 12) {
            Text("Row \(number) · \(likes) likes")
            Button("Like") { likes += 1 }
        }
    }
}

private struct ContainerTreeItem: Identifiable {
    let id: Int
    let title: String
    let children: [ContainerTreeItem]?
}
