// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// The ColorPicker: a labelled swatch that opens a panel with grid, spectrum and sliders.
struct ColorPickerView: View {
    @State private var accent = Color.blue
    @State private var background = Color.orange
    @State private var withoutOpacity = Color.green

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("ColorPicker with opacity") {
                VStack(alignment: .leading, spacing: 12) {
                    ColorPicker("Accent", selection: $accent)
                    RoundedRectangle(cornerRadius: 10).fill(accent).frame(width: 160, height: 44)
                }
            }
            ControlExample("A second one, bound to its own color") {
                VStack(alignment: .leading, spacing: 12) {
                    ColorPicker("Background", selection: $background)
                    RoundedRectangle(cornerRadius: 10).fill(background).frame(width: 160, height: 44)
                }
            }
            ControlExample("supportsOpacity: false") {
                VStack(alignment: .leading, spacing: 12) {
                    ColorPicker("Solid only", selection: $withoutOpacity, supportsOpacity: false)
                    RoundedRectangle(cornerRadius: 10).fill(withoutOpacity).frame(width: 160, height: 44)
                }
            }
        }
    }
}
