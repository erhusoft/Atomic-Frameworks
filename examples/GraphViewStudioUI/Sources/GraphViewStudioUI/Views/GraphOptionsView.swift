import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

@MainActor
struct GraphOptionsView: View {
    @Bindable var store: StudioWorkspaceStore
    @State private var showsAllGroups = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("Graph Options", systemImage: "slider.horizontal.3")
                        .font(.headline)
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer()
                    Button("Done") {
                        store.showOptionsPopover = false
                    }
                    .controlSize(.small)
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Display").font(.caption).fontWeight(.semibold).foregroundStyle(.secondary)
                    Toggle("Show Labels", isOn: $store.options.showLabels)
                        .toggleStyle(.checkbox)
                    Toggle("Show Orphans", isOn: $store.options.showOrphans)
                        .toggleStyle(.checkbox)
                    Toggle("Show Edge Labels", isOn: $store.options.showEdgeLabels)
                        .toggleStyle(.checkbox)
                    Toggle("Show Direction Arrows", isOn: $store.options.showArrows)
                        .toggleStyle(.checkbox)
                    Toggle("Show Grid", isOn: $store.options.showGrid)
                        .toggleStyle(.checkbox)
                    Toggle("Show Minimap", isOn: $store.options.showMinimap)
                        .toggleStyle(.checkbox)
                    Toggle("All Declarations", isOn: Binding(get: { store.showAllNodes }, set: { _ in store.toggleShowAllNodes() }))
                        .toggleStyle(.checkbox)

                    HStack {
                        Text("Node Scale").font(.caption)
                        Slider(value: $store.options.nodeScale, in: 0.75...1.35)
                        Text("\(Int(store.options.nodeScale * 100))%")
                            .font(.caption2)
                            .frame(width: 36, alignment: .trailing)
                    }
                    slider("Line thickness", $store.options.lineThickness)
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Force Layout").font(.caption).fontWeight(.semibold).foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        Button("Animate") {
                            store.animateLayout()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)

                        Button("Reset Layout") {
                            store.resetLayout()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    slider("Center force", $store.options.forces.centerForce)
                    slider("Group force", $store.options.forces.groupForce)
                    slider("Repel force", $store.options.forces.repelForce)
                    slider("Link strength", $store.options.forces.linkStrength)
                    slider("Link distance", $store.options.forces.linkDistance)
                    Stepper("Local Depth: \(store.options.localDepth) hop\(store.options.localDepth == 1 ? "" : "s")", value: $store.options.localDepth, in: ForceGraphOptions.localDepthRange)
                        .font(.caption)
                }

                if !store.typeCounts.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Node Types").font(.caption).fontWeight(.semibold).foregroundStyle(.secondary)
                        ForEach(store.typeCounts) { entry in
                            Toggle("\(entry.name) (\(entry.count))", isOn: Binding(
                                get: { !store.options.hiddenTypes.contains(entry.id) },
                                set: { _ in store.toggleHiddenType(entry.id) }
                            ))
                            .toggleStyle(.checkbox)
                        }
                    }
                }
                if !store.linkTypeCounts.isEmpty {
                    Divider()
                    linkTypes
                }
                if !store.modules.isEmpty {
                    Divider()
                    groups
                }
            }
            .padding(16)
        }
        .frame(width: 300, height: 420)
    }

    private func slider(_ title: String, _ value: Binding<Double>) -> some View {
        HStack {
            Text(title).font(.caption).frame(width: 82, alignment: .leading)
            Slider(value: value, in: 0...1) { Text(title) }
                .labelsHidden()
        }
    }

    private var linkTypes: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Link Types").font(.caption).fontWeight(.semibold).foregroundStyle(.secondary)
            ForEach(store.linkTypeCounts) { entry in
                Toggle("\(entry.name) (\(entry.count))", isOn: Binding(
                    get: { !store.options.hiddenLinkTypes.contains(entry.id) },
                    set: { _ in store.toggleHiddenLinkType(entry.id) }
                ))
                .toggleStyle(.checkbox)
            }
        }
    }

    /// The modules, the first ten until the others are asked for.
    private var groups: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Groups").font(.caption).fontWeight(.semibold).foregroundStyle(.secondary)
            ForEach(showsAllGroups ? store.modules : Array(store.modules.prefix(10)), id: \.self) { module in
                Toggle(isOn: Binding(
                    get: { !store.options.hiddenModules.contains(module) },
                    set: { _ in store.toggleHiddenModule(module) }
                )) {
                    HStack(spacing: 6) {
                        Circle().fill(store.moduleColor(module)).frame(width: 8, height: 8)
                        Text(module).lineLimit(1)
                    }
                }
                .toggleStyle(.checkbox)
            }
            if store.modules.count > 10 {
                Button(showsAllGroups ? "Show fewer" : "Show all \(store.modules.count)") { showsAllGroups.toggle() }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(Color.accentColor)
            }
        }
    }
}
