// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

private struct FileItem: Identifiable {
    let id: String
    var children: [FileItem]?
    init(_ id: String, _ children: [FileItem]? = nil) { self.id = id; self.children = children }
}

struct OutlineGroupView: View {
    private let files = [
        FileItem("Documents", [
            FileItem("Notes.txt"),
            FileItem("Work", [FileItem("Plan.md"), FileItem("Budget.xlsx")]),
        ]),
        FileItem("Pictures", [FileItem("Holiday.png"), FileItem("Family.png")]),
        FileItem("Readme.md"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("An OutlineGroup shows a tree you can expand") {
                OutlineGroup(files, children: \.children) { item in
                    Label(item.id, systemImage: item.children == nil ? "doc.text" : "folder")
                }
            }
        }
    }
}
