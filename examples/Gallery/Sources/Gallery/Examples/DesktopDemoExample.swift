// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// The sample the toolbar styles are compared with: a sidebar, content and detail columns whose toolbars appear as
/// each column becomes active. The windows `demo-unified`,
/// `demo-unified-no-title`, `demo-compact` and `demo-expanded` show it in each `windowToolbarStyle`.
struct DesktopDemoExample: View {
    @State private var category: String? = nil
    @State private var item: String? = nil
    @State private var columnVisibility = NavigationSplitViewVisibility.automatic
    @State private var splitStyle = SplitStyle.automatic

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            VStack(alignment: .leading, spacing: 8) {
                Picker("Split view style", selection: $splitStyle) {
                    Text("Automatic").tag(SplitStyle.automatic)
                    Text("Balanced").tag(SplitStyle.balanced)
                    Text("Prominent detail").tag(SplitStyle.prominentDetail)
                }
                List(selection: Binding(get: { category }, set: { value in category = value; item = nil })) {
                    Text("Documentos").tag("Documentos")
                    Text("Imágenes").tag("Imágenes")
                    Text("Proyectos").tag("Proyectos")
                }
            }
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                if category != nil {
                    List(selection: $item) {
                        Text("Informe Q3").tag("Informe Q3")
                        Text("Presupuesto").tag("Presupuesto")
                        Text("Contrato").tag("Contrato")
                    }
                    .toolbar {
                        ToolbarItem(placement: .principal) {
                            Button("ejemplo toolbar content") {}
                        }
                    }
                } else {
                    ContentUnavailableView("Select a Category", systemImage: "sidebar.left",
                        description: Text("Choose a category from the sidebar to see its items."))
                }
            }
            .navigationTitle("Elementos")
            .navigationSubtitle(category ?? "Category contents")
        } detail: {
            if let item, category != nil {
                VStack(alignment: .leading, spacing: 12) {
                    Text(item).font(.title)
                    Text("SwiftUI + macOS").foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(24)
                .navigationTitle(item)
                .navigationSubtitle("Project details")
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        Button("ejemplo toolbar details") {}
                    }
                }
            } else {
                ContentUnavailableView("Select an Item", systemImage: "doc",
                    description: Text("Choose an item from the list to see its details."))
            }
        }
        .modifier(SplitStyleModifier(style: splitStyle))
    }
}

private enum SplitStyle { case automatic, balanced, prominentDetail }

/// Each style is a type of its own, so the choice is a branch.
private struct SplitStyleModifier: ViewModifier {
    let style: SplitStyle

    func body(content: Content) -> some View {
        switch style {
        case .automatic: content.navigationSplitViewStyle(.automatic)
        case .balanced: content.navigationSplitViewStyle(.balanced)
        case .prominentDetail: content.navigationSplitViewStyle(.prominentDetail)
        }
    }
}
