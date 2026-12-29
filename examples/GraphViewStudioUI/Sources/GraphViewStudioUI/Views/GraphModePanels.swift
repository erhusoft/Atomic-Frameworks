import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

@MainActor
struct GraphModePanels: View {
    @Bindable var store: StudioWorkspaceStore
    let viewportWidth: Double

    var body: some View {
        switch store.mode {
        case .local:
            StudioGraphPanel(title: "Local Graph", icon: "scope", fill: store.studioPanelColor) {
                Text("Neighborhood").font(.caption).fontWeight(.semibold)
                Text("Depth \(store.options.localDepth)").font(.caption).foregroundStyle(.secondary)
                Slider(value: Binding(get: { Double(store.options.localDepth) },
                                      set: { store.options.localDepth = Int($0) }),
                       in: Double(ForceGraphOptions.localDepthRange.lowerBound)...Double(ForceGraphOptions.localDepthRange.upperBound),
                       step: 1)
                    .frame(width: 176)
                    .accessibilityLabel("Neighborhood depth")
                Toggle("Neighbor links", isOn: $store.traceNeighborLinks).toggleStyle(.checkbox)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        case .groups:
            groupPanels
        case .threeD:
            cameraPanels
        case .history:
            if let history = store.history, !history.keys.isEmpty { historyPanel(history) }
        default:
            EmptyView()
        }
    }

    private var groupPanels: some View {
        ZStack(alignment: .topLeading) {
            HStack(alignment: .top, spacing: 12) {
                StudioGraphPanel(title: "Groups", icon: "circle.hexagongrid", fill: store.studioPanelColor) {
                    Text("Groups & color rules").font(.caption).fontWeight(.semibold)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(store.referenceExplorer.modulesBySize, id: \.name) { module in
                                let hidden = store.options.hiddenModules.contains(module.name)
                                Button {
                                    store.toggleHiddenModule(module.name)
                                } label: {
                                    HStack(spacing: 6) {
                                        Circle().fill(store.moduleColor(module.name)).frame(width: 8, height: 8)
                                        Text(module.name).lineLimit(1)
                                        Spacer(minLength: 0)
                                        Text(String(module.count)).foregroundStyle(.secondary)
                                    }
                                    .opacity(hidden ? 0.42 : 1)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(module.name), \(module.count) nodes")
                            }
                        }
                    }
                    .frame(height: min(315, Double(store.referenceExplorer.modulesBySize.count) * 18))
                }
                TextField("Filter: module:Graph kind:function path:Update", text: $store.groupQuery)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 355)
                    .accessibilityLabel("Filter groups")
                Spacer(minLength: 0)
            }
            StudioGraphPanel(title: "Legend", icon: "scope", fill: store.studioPanelColor, width: 133) {
                Text("Node size").font(.caption).fontWeight(.semibold)
                sizeExample("1 – 3 links", radius: 5)
                sizeExample("4 – 15 links", radius: 9)
                sizeExample("16+ links", radius: 13)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(.bottom, 46)
        }
        .padding(12)
    }

    private func sizeExample(_ title: String, radius: Double) -> some View {
        HStack(spacing: 7) {
            Circle().fill(Color.gray).frame(width: radius, height: radius)
                .frame(width: 14)
            Text(title).foregroundStyle(.secondary)
        }
    }

    private var cameraPanels: some View {
        Group {
            if viewportWidth >= 434 {
            HStack(alignment: .top, spacing: 12) {
                camera
                Spacer(minLength: 0)
                forces
            }
            } else {
            VStack(alignment: .leading, spacing: 9) {
                camera
                forces
            }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var camera: some View {
        StudioGraphPanel(title: "3D View", icon: "cube", fill: store.studioPanelColor) {
            Text("Camera").font(.caption).fontWeight(.semibold)
            Toggle("Auto rotate", isOn: $store.autoRotate3D).toggleStyle(.checkbox)
            Toggle("Depth field", isOn: $store.showDepthField).toggleStyle(.checkbox)
            Button("Reset camera") {
                store.resetViewport()
                store.autoRotate3D = false
            }
            Text("Drag to orbit").foregroundStyle(.secondary)
        }
    }

    private var forces: some View {
        StudioGraphPanel(title: "3D Forces", icon: "cube.transparent", fill: store.studioPanelColor) {
            cameraSlider("Spread", value: $store.spread3D)
            cameraSlider("Camera speed", value: $store.cameraSpeed)
            cameraSlider("Node depth scale", value: $store.depthScale3D)
        }
    }

    private func cameraSlider(_ name: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).foregroundStyle(.secondary)
            Slider(value: value, in: 0...1)
                .frame(width: 176)
                .accessibilityLabel(name)
        }
    }

    private func historyPanel(_ history: ForceGraphTimeline) -> some View {
        let buckets = history.buckets(maximum: 10)
        let time = store.historyTime
        let visible = history.visibleIDs(at: time).count
        let new = store.recentHistoryIDs.count
        let activeBucket = buckets.firstIndex { $0.end >= time } ?? buckets.indices.last
        return StudioGraphPanel(title: "History", icon: "clock.arrow.circlepath", fill: store.studioPanelColor) {
            Text("Revision history").font(.caption).fontWeight(.semibold)
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(buckets.enumerated().reversed()), id: \.offset) { index, bucket in
                        Button {
                            store.showHistory(at: bucket.end)
                        } label: {
                            HStack {
                                Circle().fill(index == activeBucket ? Color.green : Color.gray).frame(width: 6, height: 6)
                                Text(bucket.label).lineLimit(1)
                                Spacer(minLength: 0)
                                Text("+\(bucket.added)").foregroundStyle(.secondary).monospacedDigit()
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(height: min(168, Double(buckets.count) * 20))
            Text("At this point").font(.caption).fontWeight(.semibold)
            Text("\(visible) of \(history.keys.count) nodes").foregroundStyle(.secondary)
            Text("\(new) recently added").foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

@MainActor
struct StudioGraphPanel<Content: View>: View {
    let title: String
    let icon: String
    let fill: Color
    var width: Double = 198
    @ViewBuilder let content: () -> Content
    @State private var expanded = true

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Button {
                expanded.toggle()
            } label: {
                HStack {
                    Label(title, systemImage: icon).font(.system(size: 12, weight: .semibold)).fixedSize()
                    Spacer(minLength: 4)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down").foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            if expanded { content() }
        }
        .font(.system(size: 11))
        .controlSize(.small)
        .padding(11)
        .frame(width: width, alignment: .leading)
        .background(fill)
        .cornerRadius(8)
        .shadow(color: Color.black.opacity(0.16), radius: 10, x: 0, y: 4)
        .canvasPanel()
    }
}

@MainActor
struct HistoryTimelineView: View {
    @Bindable var store: StudioWorkspaceStore
    let history: ForceGraphTimeline
    @State private var playing = false

    var body: some View {
        let buckets = history.buckets(maximum: 16)
        let largest = Double(max(1, buckets.map(\.added).max() ?? 0))
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                let first = history.label(for: history.range.lowerBound)
                let last = history.label(for: history.range.upperBound)
                Text(first == last ? "Timeline: \(first)" : "Timeline: \(first) – \(last)")
                    .fontWeight(.semibold).lineLimit(1)
                Spacer(minLength: 4)
                Text(history.label(for: store.historyTime)).foregroundStyle(.secondary).lineLimit(1)
            }
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(buckets.enumerated()), id: \.offset) { _, bucket in
                    Button { store.showHistory(at: bucket.end) } label: {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.green.opacity(bucket.end <= store.historyTime ? 0.65 : 0.24))
                            .frame(maxWidth: .infinity)
                            .frame(height: max(2, 24 * Double(bucket.added) / largest))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(bucket.label), \(bucket.added) nodes added")
                }
            }
            HStack(spacing: 9) {
                Slider(value: $store.historyProgress, in: 0...1)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("History timeline")
                Button { step(buckets, forward: false) } label: { Image(systemName: "backward.end.fill") }
                    .accessibilityLabel("Previous revision")
                Button {
                    if !playing && store.historyProgress >= 1 { store.historyProgress = 0 }
                    playing.toggle()
                } label: { Image(systemName: playing ? "pause.fill" : "play.fill") }
                    .accessibilityLabel(playing ? "Pause history" : "Play history")
                Button { step(buckets, forward: true) } label: { Image(systemName: "forward.end.fill") }
                    .accessibilityLabel("Next revision")
            }
            .buttonStyle(.plain)
        }
        .font(.system(size: 10))
        .controlSize(.small)
        .padding(10)
        .background(store.studioPanelColor)
        .cornerRadius(9)
        .shadow(color: Color.black.opacity(0.14), radius: 10, x: 0, y: 4)
        .task(id: playing) {
            while playing && store.historyProgress < 1 {
                do { try await Task.sleep(for: .milliseconds(45)) } catch { return }
                store.historyProgress = min(1, store.historyProgress + 0.009)
            }
            if !Task.isCancelled { playing = false }
        }
    }

    private func step(_ buckets: [ForceGraphTimeline.Bucket], forward: Bool) {
        let t = store.historyTime
        let previous = buckets.last { $0.end < t - history.span * 0.0001 }
        let next = buckets.first { $0.end > t + history.span * 0.0001 }
        store.showHistory(at: forward ? next?.end ?? history.range.upperBound : previous?.end ?? history.range.lowerBound)
    }
}
