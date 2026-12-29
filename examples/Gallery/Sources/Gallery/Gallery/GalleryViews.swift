// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// A row of the sidebar or of the component list that can be chosen: a rounded pill in the accent color when it is.
struct PillRow<Content: View>: View {
    let isSelected: Bool
    let minHeight: Double
    let action: () -> Void
    let content: Content

    init(isSelected: Bool, minHeight: Double = 32, action: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.isSelected = isSelected
        self.minHeight = minHeight
        self.action = action
        self.content = content()
    }

    var body: some View {
        // A plain button, so Tab reaches the row and the keyboard focus ring shows around it.
        Button(action: action) {
            HStack(spacing: 10) { content }
                .foregroundColor(isSelected ? .white : .primary)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
                .background(isSelected ? Color.accent : Color.clear)
                .cornerRadius(8)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled(isSelected)
    }
}

/// The app tile of the sidebar header and the icon tiles of the lists: a symbol on a rounded square.
struct IconTile: View {
    let symbol: String
    let size: Double
    var filled = false
    var onAccent = false

    var body: some View {
        ZStack(alignment: .center) {
            RoundedRectangle(cornerRadius: size * 0.24).fill(filled ? Color.accent : (onAccent ? Color.white : Color.cardSecondary))
            Image(systemName: symbol).font(.system(size: size * 0.42)).foregroundColor(filled ? Color.white : Color.accent)
        }
        .frame(width: size, height: size)
    }
}

/// The first column: the app, a search field and the categories.
struct GallerySidebar: View {
    @EnvironmentObject var navigation: GalleryNavigation

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                IconTile(symbol: "square.grid.2x2", size: 44, filled: true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(GalleryCatalog.framework).font(.system(size: 17, weight: .semibold))
                    Text("Components gallery").font(.caption).foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 12)
            searchBox
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    category("All", symbol: "square.grid.2x2")
                    ForEach(GalleryCatalog.groups, id: \.title) { group in category(group.title, symbol: group.symbolName) }
                }
                .padding(.horizontal, 8)
            }
        }
        .padding(.top, 6)
    }

    private var searchBox: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundColor(.secondary)
            TextField("Search components…", text: Binding(get: { navigation.search }, set: { navigation.search = $0 }))
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, 8)
        .frame(height: 28)
        .background(.cardSecondary)
        .cornerRadius(8)
        .padding(.horizontal, 12)
    }

    private func category(_ name: String, symbol: String) -> some View {
        PillRow(isSelected: navigation.category == name, action: { navigation.selectCategory(name) }) {
            Image(systemName: symbol)
            Text(name)
        }
    }
}

/// The second column: the components of the chosen category, each with its icon, name and a line about it.
struct GalleryComponentList: View {
    @EnvironmentObject var navigation: GalleryNavigation

    var body: some View {
        let visible = navigation.visibleComponents
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Components").font(.system(size: 15, weight: .semibold))
                Spacer()
                Text("\(visible.count)").foregroundColor(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
            List {
                ForEach(visible, id: \.name) { component in
                    GalleryComponentRow(component: component).listRowSeparator(.hidden)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.top, 10)
    }
}

/// The header of the third column: the component's icon, name, description and platforms.
struct GalleryDetailHeader: View {
    let component: GalleryComponent

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 16) {
                IconTile(symbol: component.symbol, size: 64, filled: true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(component.name).font(.largeTitle)
                    Text(component.summary).foregroundColor(.secondary)
                }
            }
            HStack(spacing: 8) {
                ForEach(GalleryCatalog.platforms(of: component.name), id: \.self) { platform in
                    Text(platform).font(.caption).foregroundColor(Self.color(of: platform))
                        .padding(.horizontal, 10)
                        .frame(height: 24)
                        .background(.cardSecondary)
                        .cornerRadius(12)
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 16)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private static func color(of platform: String) -> Color {
        platform == GalleryCatalog.framework ? .accent : .secondary
    }
}

/// One row of the list of components. It reads the selection itself, so choosing a component rebuilds the rows on screen
/// and not the whole list (which would lose its scroll position).
struct GalleryComponentRow: View {
    @EnvironmentObject var selection: GallerySelection
    let component: GalleryComponent

    var body: some View {
        let isSelected = selection.selected == component.name
        PillRow(isSelected: isSelected, minHeight: 56, action: { selection.selected = component.name }) {
            IconTile(symbol: component.symbol, size: 36, onAccent: isSelected)
            VStack(alignment: .leading, spacing: 2) {
                Text(component.name).font(.system(size: 13, weight: .semibold))
                Text(component.summary).font(.caption).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
        }
    }
}
