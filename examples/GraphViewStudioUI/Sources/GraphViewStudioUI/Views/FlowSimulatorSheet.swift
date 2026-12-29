import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// "Interaction Simulator": planned actions and navigation run on a virtual clock.
@MainActor
struct FlowSimulatorSheet: View {
    @Bindable var store: StudioWorkspaceStore
    @State private var selectedTrigger: String?
    @State private var startScreen: String?
    @State private var offsetX = "0"
    @State private var offsetY = "0"
    @State private var playback: Task<Void, Never>?
    @State private var traceID = 0

    private var simulator: DomainFlowSimulator? { store.flowSimulator }
    private var state: DomainSimState? { simulator?.state }
    private var trigger: DomainSimTrigger? { state?.triggers.first { $0.id == selectedTrigger } }
    private var isPlaying: Bool { playback != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            if let simulator, let state {
                HStack(alignment: .top, spacing: 18) {
                    sidebar(simulator, state: state)
                    activity(state)
                }
            } else {
                Text("Open a map to simulate its flow.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(20)
        .frame(width: 900, height: 590)
        .onDisappear { stopPlayback() }
        .onChange(of: state?.triggers.map(\.id) ?? []) { _, ids in
            if !(selectedTrigger.map(ids.contains) ?? false) { selectedTrigger = ids.first }
        }
        .onAppear {
            if selectedTrigger == nil { selectedTrigger = state?.triggers.first?.id ?? nil }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Interaction Simulator").font(.title3).fontWeight(.semibold)
                Text("Planned actions and navigation on a virtual clock")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 7) {
                Button { run() } label: { Label("Run", systemImage: "play.fill") }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canAdvance)
                Button { step() } label: { Label("Step", systemImage: "forward.frame") }
                    .disabled(!canAdvance)
                Button { stop() } label: { Label("Stop", systemImage: "stop.fill") }
                    .disabled(!(state?.inProgress ?? false) && state?.nextTimer == nil)
                Button { reset() } label: { Label("Reset", systemImage: "arrow.counterclockwise") }
            }
            .controlSize(.small)
        }
    }

    private func sidebar(_ simulator: DomainFlowSimulator, state: DomainSimState) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            panel {
                Text("CURRENT SCREEN").font(sectionStyle)
                Text(state.screenName ?? "No screen").font(.title3).fontWeight(.semibold).lineLimit(1)
                Text(state.path.isEmpty ? "—" : state.path.joined(separator: "\n"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Picker("Start", selection: $startScreen) {
                Text("Project start").tag(Optional<String>.none)
                ForEach(simulator.screens) { screen in
                    Text("Start at \(screen.name)").tag(Optional(screen.id))
                }
            }
            .onChange(of: startScreen) { _, _ in reset() }
            Text("TRIGGER").font(sectionStyle)
            Picker("Trigger", selection: $selectedTrigger) {
                Text("No planned triggers").tag(Optional<String>.none)
                ForEach(state.triggers) { trigger in
                    Text(trigger.title + (trigger.disabled ? " · Disabled" : "")).tag(Optional(trigger.id))
                }
            }
            .disabled(state.triggers.isEmpty || isPlaying)
            if trigger?.takesOffset == true {
                HStack(spacing: 6) {
                    Text("X").font(.caption)
                    TextField("0", text: $offsetX).textFieldStyle(.roundedBorder).frame(width: 70)
                    Text("Y").font(.caption)
                    TextField("0", text: $offsetY).textFieldStyle(.roundedBorder).frame(width: 70)
                }
                Text("Enter the drag or scroll displacement, then Run.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            HStack(spacing: 9) {
                Text("Clock · \(clock(state.time))").monospacedDigit()
                if let next = state.nextTimer {
                    Button("Next Timer") { simulator.advanceToNextTimer() }
                        .disabled(isPlaying)
                    Text("at \(clock(next))").foregroundStyle(.secondary)
                }
            }
            .font(.caption)
            if let alert = state.alert {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Simulated alert").font(sectionStyle)
                    Text(alert).font(.caption)
                    Button("Dismiss") { simulator.dismissAlert() }.controlSize(.small)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(store.studioPanelColor)
                .cornerRadius(8)
            }
        }
        .frame(width: 275, alignment: .leading)
    }

    private func activity(_ state: DomainSimState) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(statusLine(state))
                .font(.caption)
                .foregroundStyle(state.status == .failed ? Color.red : Color.gray)
            Text("VARIABLES").font(sectionStyle)
            ScrollView {
                Text(state.variables.isEmpty ? "No project variables." : state.variables.joined(separator: "\n"))
                    .font(.system(size: 11, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(8)
            }
            .frame(height: 125)
            .background(store.studioPanelColor)
            .cornerRadius(8)
            Text("TRACE").font(sectionStyle)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(state.trace) { entry in
                            HStack(spacing: 8) {
                                Text(String(format: "%7.3f s", entry.time)).monospacedDigit().foregroundStyle(.secondary)
                                Text(entry.message)
                                Spacer(minLength: 0)
                            }
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(color(for: entry.kind))
                            .id(entry.id)
                        }
                    }
                    .padding(8)
                }
                .frame(maxHeight: .infinity)
                .background(store.studioPanelColor)
                .cornerRadius(8)
                .onChange(of: state.trace.count) { _, count in
                    if count > 0 { proxy.scrollTo(count - 1, anchor: .bottom) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func clock(_ seconds: Double) -> String { String(format: "%g s", seconds) }

    private var sectionStyle: Font { .system(size: 10.5, weight: .semibold) }

    private func panel<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 7, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(store.studioPanelColor)
            .cornerRadius(8)
    }

    private func statusLine(_ state: DomainSimState) -> String {
        var line: String
        switch state.status {
        case .idle: line = "Ready"
        case .running: line = isPlaying ? "Running" : "Ready to step"
        case .waiting: line = "Waiting on the virtual clock"
        case .failed: line = "Stopped with an error"
        case .cancelled: line = "Stopped"
        }
        if state.animationsActive { line += " · Animation active" }
        return line
    }

    private func color(for kind: DomainSimTraceEntry.Kind) -> Color {
        switch kind {
        case .error: .red
        case .event: Color(red: 0.055, green: 0.61, blue: 0.75)
        case .clock: Color.gray
        default: store.isDarkMode ? Color.white : Color.black
        }
    }

    /// Run and Step either fire the chosen trigger or continue what is queued.
    private var canAdvance: Bool {
        guard let state, !isPlaying else { return false }
        if state.inProgress { return true }
        guard let trigger, !trigger.disabled, !trigger.isTimer else { return false }
        return true
    }

    private func fireSelection() {
        guard let state, !state.inProgress, let trigger else { return }
        let offset: (x: Double, y: Double)? = trigger.takesOffset
            ? (Double(offsetX) ?? .nan, Double(offsetY) ?? .nan) : nil
        simulator?.fire(trigger.id, offset: offset)
    }

    private func step() {
        if state?.inProgress != true { fireSelection() }
        simulator?.step()
    }

    private func run() {
        guard playback == nil else { return }
        fireSelection()
        playback = Task { [weak simulator] in
            while !Task.isCancelled, simulator?.state.inProgress == true {
                simulator?.step()
                try? await Task.sleep(for: .milliseconds(85))
            }
            playback = nil
        }
    }

    private func stopPlayback() {
        playback?.cancel()
        playback = nil
    }

    private func stop() {
        stopPlayback()
        simulator?.stop()
    }

    private func reset() {
        stopPlayback()
        simulator?.reset(startingAt: startScreen)
    }
}
