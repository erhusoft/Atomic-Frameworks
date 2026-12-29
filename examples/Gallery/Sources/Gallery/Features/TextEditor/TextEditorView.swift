// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct TextEditorView: View {
    @State private var notes = "A TextEditor edits several lines.\nPress Enter for a new line; the text wraps when a line is longer than the editor."

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A TextEditor") {
                TextEditor(text: $notes)
                Text("\(notes.count) characters").foregroundStyle(.secondary)
            }
        }
    }
}
