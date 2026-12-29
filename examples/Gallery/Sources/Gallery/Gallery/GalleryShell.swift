// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// The page title and a short explanation, using macOS-style content spacing.
struct PageHeader: View {
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.largeTitle)
            Text(GalleryCatalog.summary(of: title)).foregroundColor(.secondary)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

/// A clear section heading before each component's interactive presentation.
struct ExampleSectionHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Interactive examples").font(.system(size: 20, weight: .semibold))
            Text("Try the styles, states, and options supported by this component.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A presentation card with a live example, optional settings, and expandable source.
struct ControlExample<Example: View, Options: View>: View {
    let header: String
    let example: Example
    let options: Options?
    @State private var showsSource = false

    init(_ header: String, @ViewBuilder example: () -> Example) where Options == EmptyView {
        self.header = header
        self.example = example()
        self.options = nil
    }

    init(_ header: String, @ViewBuilder example: () -> Example, @ViewBuilder options: () -> Options) {
        self.header = header
        self.example = example()
        self.options = options()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(header).font(.system(size: 15, weight: .semibold))
            if let options {
                HStack(alignment: .top, spacing: 20) {
                    VStack(alignment: .leading, spacing: 10) { example }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .leading, spacing: 8) { options }
                        .padding(.leading, 16)
                        .frame(minWidth: 190, alignment: .leading)
                }
            } else {
                VStack(alignment: .leading, spacing: 10) { example }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let code = ExampleSources.code(for: header) {
                DisclosureGroup("Source code", isExpanded: $showsSource) {
                    Text(code)
                        .font(.system(.body, design: .monospaced))
                        .foregroundColor(Color(hex: 0xD4D4D4))
                        .textSelection(.enabled)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(hex: 0x1E1E1E))
                        .cornerRadius(10)
                }
                .font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(16)
        .background(Color.card)
        .cornerRadius(12)
        .padding(.bottom, 12)
    }
}
