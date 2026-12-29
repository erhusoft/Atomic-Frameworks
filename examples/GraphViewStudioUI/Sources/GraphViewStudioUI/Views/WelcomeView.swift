import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

@MainActor
struct WelcomeView: View {
    @Bindable var store: StudioWorkspaceStore

    var body: some View {
        HStack(spacing: 0) {
            leftColumn
                .frame(width: 440)
                .padding(32)

            Divider()

            rightRecentsColumn
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var leftColumn: some View {
        VStack(alignment: .leading, spacing: 14) {
            constellationBanner
                .frame(height: 110)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Text("GraphView Studio")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                }
                Text("Running on \(store.backendName) · Real SwiftSyntax & Domain Engine")
                    .font(.caption)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.blue.opacity(0.16))
                    .cornerRadius(999)
                Text("Explore Swift code as a living graph, import Markdown notes, or open a saved JSON map.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 8) {
                actionCard(
                    symbol: "wand.and.stars",
                    title: "Map Swift Code…",
                    detail: "Parse a Swift folder with SwiftSyntax and build its call graph"
                ) {
                    store.requestImport(.swiftFolder)
                }

                actionCard(
                    symbol: "doc.text.magnifyingglass",
                    title: "Import Markdown Notes…",
                    detail: "Build a knowledge graph from [[wiki-links]] in a folder"
                ) {
                    store.requestImport(.markdownFolder)
                }

                actionCard(
                    symbol: "folder",
                    title: "Open Existing Map…",
                    detail: "Continue from a saved .json ProjectMap or neutral graph"
                ) {
                    store.requestImport(.jsonMap)
                }

                actionCard(
                    symbol: "plus.square.dashed",
                    title: "New Empty Map",
                    detail: "Start from a blank editable canvas"
                ) {
                    store.newEmptyMap()
                }
            }

            HStack(spacing: 12) {
                Button("Open Architecture Demo") {
                    store.loadBuiltInSample()
                }
                .buttonStyle(.borderedProminent)

                Spacer()

                Picker("Appearance", selection: $store.appearance) {
                    ForEach(StudioAppearance.allCases) { appearance in
                        Text(appearance.title).tag(appearance)
                    }
                }
                .labelsHidden()
                .fixedSize()
            }
            .padding(.top, 4)

            Spacer(minLength: 0)
        }
    }

    private var rightRecentsColumn: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent Maps & Folders")
                    .font(.headline)
                Spacer()
                Text("\(store.recentURLs.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if store.recentURLs.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "clock")
                        .font(.system(size: 28))
                        .foregroundStyle(.secondary)
                    Text("No recent maps")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    Text("Maps and Swift folders you open will appear here.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(store.recentURLs, id: \.self) { url in
                            HStack(spacing: 10) {
                                Button {
                                    store.openRecent(url)
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: url.pathExtension == "json" ? "doc.text" : "folder.fill")
                                            .foregroundStyle(.blue)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(url.lastPathComponent)
                                                .font(.body)
                                                .foregroundStyle(.primary)
                                                .lineLimit(1)
                                            Text(url.deletingLastPathComponent().path)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                        Spacer()
                                    }
                                }
                                .buttonStyle(.plain)

                                Button {
                                    store.removeRecent(url)
                                } label: {
                                    Image(systemName: "xmark.circle")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.borderless)
                            }
                            .padding(10)
                            .background(Color.gray.opacity(0.10))
                            .cornerRadius(8)
                        }
                    }
                }
            }
        }
    }

    private func actionCard(symbol: String, title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(.blue)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .background(Color.gray.opacity(0.12))
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.gray.opacity(0.24), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var constellationBanner: some View {
        Canvas { context, size in
            let pts: [CGPoint] = [
                CGPoint(x: size.width * 0.12, y: size.height * 0.65),
                CGPoint(x: size.width * 0.30, y: size.height * 0.28),
                CGPoint(x: size.width * 0.52, y: size.height * 0.58),
                CGPoint(x: size.width * 0.72, y: size.height * 0.25),
                CGPoint(x: size.width * 0.88, y: size.height * 0.62),
            ]
            var lines = Path()
            for i in 0..<(pts.count - 1) {
                lines.move(to: pts[i])
                lines.addLine(to: pts[i + 1])
            }
            lines.move(to: pts[1])
            lines.addLine(to: pts[3])
            context.stroke(lines, with: .color(Color.blue.opacity(0.35)), lineWidth: 1.5)
            for (idx, pt) in pts.enumerated() {
                let r: Double = idx == 2 ? 7 : 5
                let rect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: rect), with: .color(idx == 2 ? Color.purple : Color.blue))
            }
        }
        .background(Color.blue.opacity(0.06))
        .cornerRadius(12)
    }
}
