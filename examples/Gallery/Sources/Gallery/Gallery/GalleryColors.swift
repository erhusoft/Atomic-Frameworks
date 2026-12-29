// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import AppKit
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// The colors of the gallery, by the role they have in it.
extension Color {
    static let accent = Color.accentColor
    static let card = Color(nsColor: .controlBackgroundColor)
    static let cardSecondary = Color.primary.opacity(0.06)
    static let cardStroke = Color.primary.opacity(0.12)
    static let separator = Color(nsColor: .separatorColor)
    static let windowBackground = Color(nsColor: .windowBackgroundColor)

    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

extension ShapeStyle where Self == Color {
    static var accent: Color { .accent }
    static var card: Color { .card }
    static var cardSecondary: Color { .cardSecondary }
    static var cardStroke: Color { .cardStroke }
}
