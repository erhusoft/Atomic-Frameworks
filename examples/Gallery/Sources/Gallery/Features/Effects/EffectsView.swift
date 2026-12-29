// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct EffectsView: View {
    @State private var tapped = "Tap the front square"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("shadow") {
                HStack(spacing: 24) {
                    Text("Card").padding(16).background(.card).cornerRadius(10)
                        .shadow(radius: 8, y: 3)
                    Text("Tinted").padding(16).background(.card).cornerRadius(10)
                        .shadow(color: Color(red: 0, green: 0.4, blue: 1, opacity: 0.5), radius: 10)
                }
                .padding(12)
            }

            ControlExample("zIndex orders overlapping views") {
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(.red).frame(width: 70, height: 70).zIndex(1)
                    Rectangle().fill(.blue).frame(width: 70, height: 70).padding(.leading, 30).padding(.top, 30)
                }
                .frame(height: 110, alignment: .topLeading)
            }

            ControlExample("scaleEffect and rotationEffect") {
                HStack(spacing: 48) {
                    Button("Scaled x1.6") { tapped = "Scaled button" }.scaleEffect(1.6)
                    Text("Turned").padding(8).background(.card).cornerRadius(6).rotationEffect(.degrees(-12))
                    Button("Both") { tapped = "Rotated button" }.scaleEffect(1.3).rotationEffect(.degrees(20))
                }
                .padding(.vertical, 18).padding(.horizontal, 20)
            }

            ControlExample("clipped and allowsHitTesting") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("This long text is cut at the frame, it does not spill out").frame(width: 140, height: 20).clipped().border(.cardStroke)
                    Button("Disabled by allowsHitTesting") { tapped = "It should not run" }.allowsHitTesting(false)
                    Button("A normal button") { tapped = "Normal button" }
                    Text(tapped).foregroundStyle(.secondary)
                }
            }
        }
    }
}
