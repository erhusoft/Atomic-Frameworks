import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// The frames and the memory of the app now, and the last measurement of each variant of the app in this scene.
@MainActor
struct PerformancePanel: View {
    let store: StudioWorkspaceStore
    @State private var meter = PerformanceMeter()

    private static let backends = [("SwiftUI", "Native SwiftUI"), ("AtomicUI", "AtomicUI")]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            row("FPS", String(format: "%.0f", meter.current.framesPerSecond))
            row("Worst Frame", String(format: "%.0f ms", meter.current.worstFrame))
            row("Canvas Draws", String(format: "%.0f /s", meter.current.drawsPerSecond))
            row("CPU", String(format: "%.0f%%", meter.current.processor))
            row("Memory", String(format: "%.0f MB (peak %.0f)", meter.current.memory, meter.peakMemory))
            Divider()
            comparison
        }
        .onAppear { meter.start() }
        .onDisappear { meter.stop() }
    }

    private var found: [PerformanceRecord?] {
        Self.backends.map { meter.records[PerformanceLog.key(backend: $0.1, scene: store.performanceScene)] }
    }

    @ViewBuilder
    private var comparison: some View {
        let found = found
        columns("Zoom Test", Self.backends.map(\.0), isHeader: true)
        columns("FPS", found.map { format("%.0f", $0?.reading.framesPerSecond) })
        columns("Worst", found.map { format("%.0f ms", $0?.reading.worstFrame) })
        columns("Draws", found.map { format("%.0f /s", $0?.reading.drawsPerSecond) })
        columns("CPU", found.map { format("%.0f%%", $0?.reading.processor) })
        columns("Memory", found.map { format("%.0f MB", $0?.reading.memory) })
        if let first = found[0], let second = found[1], first.windowSize != second.windowSize {
            Text("Windows differ: \(first.windowSize) and \(second.windowSize)")
                .font(.caption2)
                .foregroundStyle(.orange)
        }
        if let failure = meter.failure {
            Text(failure).font(.caption2).foregroundStyle(.red)
        }
        Button(meter.isMeasuring ? "Measuring…" : "Measure 5 s") { store.measurePerformance(with: meter) }
            .font(.caption2)
            .disabled(meter.isMeasuring)
            .help("Zooms the canvas for 5 seconds. Do it in both apps, with the same project, mode and window size.")
    }

    private func format(_ format: String, _ value: Double?) -> String {
        value.map { String(format: format, $0) } ?? "—"
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.caption2).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.caption2).fontWeight(.medium).monospacedDigit().lineLimit(1)
        }
    }

    private func columns(_ label: String, _ values: [String], isHeader: Bool = false) -> some View {
        HStack(spacing: 4) {
            Text(label).font(.caption2).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            ForEach(values.indices, id: \.self) { index in
                Text(values[index]).font(.caption2).fontWeight(isHeader ? .semibold : .medium).monospacedDigit().lineLimit(1)
                    .frame(width: 58, alignment: .trailing)
            }
        }
    }
}
