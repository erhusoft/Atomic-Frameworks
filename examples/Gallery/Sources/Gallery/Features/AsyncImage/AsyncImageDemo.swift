// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct AsyncImageDemo: View {
    private let photo = URL(string: "https://upload.wikimedia.org/wikipedia/commons/4/47/PNG_transparency_demonstration_1.png")

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("An image from a URL, with a placeholder while it downloads") {
                AsyncImage(url: photo) { image in
                    image.resizable()
                } placeholder: {
                    ProgressView()
                }
                .frame(width: 160, height: 120)
            }

            ControlExample("Every stage in your hands") {
                AsyncImage(url: photo) { phase in
                    if phase.image != nil {
                        Text("Loaded").foregroundStyle(.green)
                    } else if phase.error != nil {
                        Text("Could not load").foregroundStyle(.red)
                    } else {
                        Text("Loading...").foregroundStyle(.secondary)
                    }
                }
            }

            ControlExample("A bad address fails") {
                AsyncImage(url: URL(string: "https://example.invalid/nothing.png")) { phase in
                    if let error = phase.error { Text("Failed: \(error.localizedDescription)").foregroundStyle(.red) }
                    else { Text("Loading...").foregroundStyle(.secondary) }
                }
            }
        }
    }
}
