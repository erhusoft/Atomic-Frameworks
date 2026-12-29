// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct HelpView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("help shows a tip after the pointer rests on a control") {
                Button("Save") {}
                    .help("Save the document")
            }

            ControlExample("A tip can go on a field, a toggle or a whole group") {
                HStack(spacing: 12) {
                    TextField("Name", text: .constant("")).frame(width: 160)
                        .help("Your name, as it appears on the invoice")
                    Toggle("Notify me", isOn: .constant(true))
                        .help("Send an email when the order ships")
                }
            }

            ControlExample("A tip set on something inside wins over the group's") {
                HStack(spacing: 8) {
                    Button("Cut") {}.help("Cut the selection")
                    Button("Copy") {}
                    Button("Paste") {}
                }
                .help("Edit commands")
            }
        }
    }
}
