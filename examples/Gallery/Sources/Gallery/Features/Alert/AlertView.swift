// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct AlertView: View {
    @EnvironmentObject var dialog: GalleryDialog
    @State private var asksToConfirm = false
    @State private var chosen = "none yet"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("An alert with three buttons") {
                Button("Save your work?") { dialog.showsDialog = true }
                Text("Last answer: \(dialog.dialogAnswer)").foregroundColor(.secondary)
            }
            ControlExample("A confirmationDialog with a destructive action") {
                Button("Delete the file") { asksToConfirm = true }
                    .confirmationDialog("Delete this file?", isPresented: $asksToConfirm) {
                        Button("Delete", role: .destructive) { chosen = "Delete" }
                        Button("Keep") { chosen = "Keep" }
                        Button("Cancel", role: .cancel) { chosen = "Cancel" }
                    } message: {
                        Text("It cannot be recovered.")
                    }
                Text("Last answer: \(chosen)").foregroundColor(.secondary)
            }
        }
    }
}
