// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct SymbolsView: View {
    @State private var search = ""
    private var matchingNames: [String] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = SymbolCatalog.names.filter {
            query.isEmpty || $0.localizedCaseInsensitiveContains(query)
        }
        return Array(matches.prefix(query.isEmpty ? 72 : 120))
    }
    private var matchCount: Int {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return query.isEmpty ? SymbolCatalog.names.count : SymbolCatalog.names.filter {
            $0.localizedCaseInsensitiveContains(query)
        }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("SF Symbols with Image(systemName:)") {
                Text("Use the name of a symbol with Image(systemName:), such as house, trash, or gearshape.")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            ControlExample("Label styles") {
                HStack(spacing: 24) {
                    Label("Favorites", systemImage: "star")
                    Label("Favorites", systemImage: "star").labelStyle(.iconOnly)
                    Label("Favorites", systemImage: "star").labelStyle(.titleOnly)
                    Label("Featured", systemImage: "star").symbolVariant(.fill)
                    Label(title: { Text("Custom") }, icon: { Image(systemName: "heart") })
                }
            }

            ControlExample("Names and fill variants") {
                HStack(spacing: 24) {
                    variantCell("star", variant: .none)
                    variantCell("star", variant: .fill)
                    variantCell("heart", variant: .fill)
                }
            }

            ControlExample("Button(action:label:) with Label") {
                Button(action: {}) {
                    Label("Favorites", systemImage: "star")
                }
            }

            ControlExample("Browse names for Image(systemName:)") {
                VStack(alignment: .leading, spacing: 12) {
                    TextField("Search symbol names", text: $search)
                    Text("Showing \(matchingNames.count) of \(matchCount) matches")
                        .font(.caption).foregroundColor(.secondary)
                    ForEach(Array(stride(from: 0, to: matchingNames.count, by: 4)), id: \.self) { start in
                        HStack(spacing: 12) {
                            ForEach(start..<min(start + 4, matchingNames.count), id: \.self) { index in
                                symbolCell(matchingNames[index])
                            }
                        }
                    }
                }
            }

            ControlExample("Symbol image scales") {
                HStack(spacing: 24) {
                    scaledSymbol("small", scale: .small)
                    scaledSymbol("medium", scale: .medium)
                    scaledSymbol("large", scale: .large)
                }
            }
        }
    }

    private func symbolCell(_ name: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: name).frame(width: 28, height: 28)
            Text(name).font(.caption).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 64)
    }

    private func scaledSymbol(_ title: String, scale: Image.Scale) -> some View {
        VStack(spacing: 6) {
            Image(systemName: "star").imageScale(scale).frame(width: 32, height: 32)
            Text(title).font(.caption).foregroundColor(.secondary)
        }
    }

    private func variantCell(_ name: String, variant: SymbolVariants) -> some View {
        let image = Image(systemName: name).symbolVariant(variant)
        let resolvedName = name + (variant == .fill ? ".fill" : "")
        return VStack(spacing: 6) {
            image.frame(width: 28, height: 28)
            Text(resolvedName).font(.caption).foregroundColor(.secondary)
        }
    }
}
