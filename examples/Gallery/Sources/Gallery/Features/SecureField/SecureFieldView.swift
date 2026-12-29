// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct SecureFieldView: View {
    @State private var password = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("A SecureField") {
                SecureField("Enter a password", text: $password)
                Text("Characters: \(password.count)").foregroundStyle(.secondary)
                Text("Copy and cut are disabled for this field.").foregroundStyle(.secondary)
            }
        }
    }
}
