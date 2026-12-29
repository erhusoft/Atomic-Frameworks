// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct TableView: View {
    @State private var selectedPerson: Int?
    @State private var selectedPeople: Set<Int> = []
    @State private var showsColumnHeaders = false
    @State private var sortOrder: [KeyPathComparator<TablePerson>] = [KeyPathComparator(\.name)]
    private let people = [
        TablePerson(id: 1, name: "Ada Lovelace", role: "Mathematician", city: "London"),
        TablePerson(id: 2, name: "Grace Hopper", role: "Computer scientist", city: "New York"),
        TablePerson(id: 3, name: "Katherine Johnson", role: "Mathematician", city: "White Sulphur Springs"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("Columns from values and custom cell content") {
                Table(people) {
                    TableColumn("Name", value: \.name).width(150)
                    TableColumn("Role", value: \.role).width(190)
                    TableColumn("City") { person in
                        Label(person.city, systemImage: "mappin.and.ellipse")
                    }
                }
            }.frame(height: 280)

            ControlExample("Select a row") {
                VStack(alignment: .leading, spacing: 8) {
                    Table(sortedPeople, selection: $selectedPerson, sortOrder: $sortOrder) {
                        TableColumn("Name", value: \.name).width(170)
                        TableColumn("City", sortUsing: KeyPathComparator(\.city)) { person in
                            Label(person.city, systemImage: "mappin.and.ellipse")
                        }.width(190)
                    }
                    Text(selectedPerson.map { "Selected person: \($0)" } ?? "No row selected")
                        .foregroundStyle(.secondary)
                }
            }.frame(height: 280)

            ControlExample("Select multiple rows") {
                VStack(alignment: .leading, spacing: 8) {
                    Table(people, selection: $selectedPeople) {
                        TableColumn("Name", value: \.name).width(170)
                        TableColumn("Role", value: \.role).width(190)
                    }
                    Text("Selected IDs: \(selectedPeople.sorted().map(String.init).joined(separator: ", "))")
                        .foregroundStyle(.secondary)
                }
            }.frame(height: 280)

            ControlExample("Inset table style") {
                Table(people, selection: $selectedPerson) {
                    TableColumn("Name", value: \.name).width(170)
                    TableColumn("City", value: \.city).width(190)
                }
                .tableStyle(.inset)
            }.frame(height: 240)

            ControlExample("Bordered table without stripes") {
                Table(people) {
                    TableColumn("Name", value: \.name).width(170)
                    TableColumn("Role", value: \.role).width(190)
                }
                .tableStyle(.bordered)
                .alternatingRowBackgrounds(.disabled)
            }.frame(height: 240)

            ControlExample("Alternating list rows") {
                List(selection: $selectedPerson) {
                    ForEach(people) { person in Text(person.name) }
                }
                .alternatingRowBackgrounds()
            }.frame(height: 220)

            ControlExample("List section separators") {
                List(selection: $selectedPerson) {
                    Section("Team") {
                        ForEach(people) { person in Text(person.name) }
                    }
                    .headerProminence(.increased)
                    .listSectionSeparator(.visible)
                    .listSectionSeparatorTint(.blue, edges: .top)
                    Section("Other") {
                        Text("Unassigned").tag(999)
                    }
                    .listSectionSeparator(.visible, edges: .bottom)
                }
            }.frame(height: 280)

            ControlExample("Sidebar item tints") {
                List(selection: $selectedPerson) {
                    Label("Favorites", systemImage: "star").listItemTint(.red).tag(101)
                    Label("Places", systemImage: "mappin.and.ellipse").listItemTint(.fixed(.green)).tag(102)
                    Section("Monochrome") {
                        Label("People", systemImage: "person").tag(103)
                        Label("Inherited tint", systemImage: "folder").listItemTint(nil as Color?).tag(104)
                    }
                    .listItemTint(.monochrome)
                }
                .listStyle(.sidebar)
                .listItemTint(.preferred(.blue))
            }.frame(height: 260)

            ControlExample("Generated list sections") {
                List {
                    ForEach(0..<20, id: \.self) { section in
                        Section("Group \(section + 1)") {
                            ForEach(0..<4, id: \.self) { row in
                                Text("Row \(row + 1)")
                            }
                        }
                        .headerProminence(.increased)
                        .listSectionSeparator(.visible, edges: .bottom)
                    }
                }
                .alternatingRowBackgrounds()
            }.frame(height: 300)

            ControlExample("List row separator edges") {
                List(selection: $selectedPerson) {
                    Text("Top blue").listRowSeparator(.visible, edges: .top)
                        .listRowSeparatorTint(.blue, edges: .top).tag(201)
                    Text("Bottom green").listRowSeparator(.visible, edges: .bottom)
                        .listRowSeparatorTint(.green, edges: .bottom).tag(202)
                    Text("Both, with different colors").listRowSeparator(.visible)
                        .listRowSeparatorTint(.blue, edges: .top)
                        .listRowSeparatorTint(.red, edges: .bottom).tag(203)
                    Text("Only bottom remains").listRowSeparator(.visible)
                        .listRowSeparator(.hidden, edges: .top).tag(204)
                }
            }.frame(height: 250)

            ControlExample("List row insets") {
                List(selection: $selectedPerson) {
                    Text("Leading 28").listRowInsets(EdgeInsets(top: 0, leading: 28, bottom: 0, trailing: 0)).tag(301)
                    Text("Horizontal 24, vertical 10")
                        .listRowInsets(EdgeInsets(top: 10, leading: 24, bottom: 10, trailing: 24)).tag(302)
                    Text("nil keeps the default insets").listRowInsets(nil).tag(303)
                    Text("All edges 12")
                        .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12)).tag(304)
                }
            }.frame(height: 330)

            ControlExample("Minimum list row height") {
                List(selection: $selectedPerson) {
                    Text("At least 48 points").tag(401)
                    Text("Insets remain part of the row").listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0)).tag(402)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("A taller row")
                        Text("Content can exceed the minimum")
                        Text("The row grows to fit")
                    }.tag(403)
                }
                .environment(\.defaultMinListRowHeight, 48)
                .alternatingRowBackgrounds()
            }.frame(height: 270)

            ControlExample("Minimum list header height") {
                HStack(alignment: .top, spacing: 16) {
                    List {
                        Section("At least 44 points") { Text("First row") }
                        Section {
                            Text("Content can exceed the minimum")
                        } header: {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("A taller header")
                                Text("Second line")
                                Text("Third line")
                            }
                        }
                    }
                    .environment(\.defaultMinListHeaderHeight, 44)
                    List {
                        Section("Automatic height") { Text("Local nil restores automatic height") }
                        Section { Text("No header, no reserved space") }
                    }
                    .environment(\.defaultMinListHeaderHeight, nil)
                }
                .environment(\.defaultMinListHeaderHeight, 64)
            }.frame(height: 320)

            ControlExample("Table column header visibility") {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Show column headers", isOn: $showsColumnHeaders)
                    Table(sortedPeople, selection: $selectedPerson, sortOrder: $sortOrder) {
                        TableColumn("Name", value: \.name).width(170)
                        TableColumn("City", value: \.city).width(190)
                    }
                    .tableStyle(.inset)
                    .tableColumnHeaders(showsColumnHeaders ? .visible : .hidden)
                    .frame(height: 160)
                    Text("Automatic restores the standard header")
                    Table(people) {
                        TableColumn("Name", value: \.name).width(170)
                        TableColumn("Role", value: \.role).width(190)
                    }
                    .tableStyle(.bordered)
                    .tableColumnHeaders(.automatic)
                    .frame(height: 160)
                }
                .tableColumnHeaders(.hidden)
            }.frame(height: 420)

            ControlExample("A table with 1,000 rows") {
                Table(largeDataset) {
                    TableColumn("Name", value: \.name).width(170)
                    TableColumn("Role", value: \.role).width(190)
                    TableColumn("City", value: \.city).width(180)
                }
            }
            .frame(height: 280)

            ControlExample("Sort order owned by the parent view") {
                VStack(alignment: .leading, spacing: 8) {
                    Table(sortedPeople, sortOrder: $sortOrder) {
                        TableColumn("Name", value: \.name).width(170)
                        TableColumn("Role", value: \.role).width(190)
                        TableColumn("City", value: \.city).width(180)
                    }
                    Text("Click the column headers to change the order")
                        .foregroundStyle(.secondary)
                }
            }
            .frame(height: 280)
        }
    }

    // As in SwiftUI, a table says the order that was asked for and its owner sorts the rows.
    private var sortedPeople: [TablePerson] { people.sorted(using: sortOrder) }

    private var largeDataset: [TablePerson] {
        (1...1_000).map { number in
            TablePerson(id: number + 10, name: "Person \(number)", role: "Department \(number % 12 + 1)",
                        city: "Office \(number % 8 + 1)")
        }
    }
}

private struct TablePerson: Identifiable {
    let id: Int
    let name: String
    let role: String
    let city: String
}
