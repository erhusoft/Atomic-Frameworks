// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// A window that shows the parts of a macOS-style toolbar in a custom title bar: a pair of navigation buttons as one
/// control, the app icon and name, a search field and a view switcher with icons. It uses `ControlGroup`,
/// `Button(action:label:)`, a segmented `Picker` with icon options, `.toolbar` and `.searchable`; open it with
/// `openWindow(id: "example-studio")`.
struct StudioExample: View {
    @State private var page: String? = "Inicio"
    @State private var layout = "grid"
    @State private var query = ""

    private let pages = [("Inicio", "house"), ("Proyectos", "folder"), ("Documentos", "doc.text"), ("Ajustes", "gearshape")]

    var body: some View {
        NavigationSplitView {
            List(selection: $page) {
                ForEach(pages, id: \.0) { item in
                    Label(item.0, systemImage: item.1).tag(item.0)
                }
            }
        } detail: {
            VStack(alignment: .leading, spacing: 8) {
                Text(page ?? "").font(.largeTitle)
                Text(layout == "grid" ? "Shown as a grid" : "Shown as a list").foregroundColor(.secondary)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                ControlGroup {
                    Button { } label: { Image(systemName: "chevron.left") }
                    Button { } label: { Image(systemName: "chevron.right") }
                }
            }
            ToolbarItem(placement: .navigation) { Divider().frame(height: 20) }
            ToolbarItem(placement: .navigation) { AppBadge() }
            ToolbarItem(placement: .navigation) { Text("Swift Studio").font(.system(size: 17, weight: .semibold)) }
            ToolbarItem(placement: .primaryAction) {
                Picker("", selection: $layout) {
                    Image(systemName: "square.grid.2x2").tag("grid")
                    Image(systemName: "list.bullet").tag("list")
                }
                .pickerStyle(.segmented)
            }
        }
        .searchable(text: $query, prompt: "Buscar…")
    }
}

/// The app's icon: an accent-colored rounded square with a symbol, 24 by 24. An image, not a button.
private struct AppBadge: View {
    var body: some View {
        ZStack(alignment: .center) {
            RoundedRectangle(cornerRadius: 6).fill(.accent)
            Image(systemName: "house").foregroundColor(.white)
        }
        .frame(width: 24, height: 24)
    }
}
