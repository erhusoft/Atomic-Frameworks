import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

@MainActor
struct FlowDemoView: View {
    @Bindable var store: StudioWorkspaceStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(store.flowScreens) { screen in
                        screenCard(screen)
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            if !store.simulationLog.isEmpty {
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("Flow Simulator Trace", systemImage: "play.circle.fill")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(.purple)
                        Spacer()
                        Button("Clear") {
                            store.simulationLog = []
                        }
                        .controlSize(.small)
                    }
                    ForEach(Array(store.simulationLog.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .background(Color.purple.opacity(0.08))
            }
        }
    }

    private func screenCard(_ screen: FlowScreen) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "rectangle.on.rectangle")
                    .foregroundStyle(.purple)
                Text(screen.name)
                    .font(.headline)
                Spacer()
                if screen.isStartScreen {
                    Text("START")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.green.opacity(0.2))
                        .cornerRadius(4)
                }
            }

            Divider()

            ForEach(screen.triggers) { trigger in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(trigger.title)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Spacer()
                        Button("Simulate") {
                            store.openFlowSimulator()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.purple)
                        .controlSize(.small)
                    }

                    ForEach(trigger.steps) { step in
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.turn.down.right")
                                .font(.caption2)
                                .foregroundStyle(.purple)
                            Text(step.title)
                                .font(.caption)
                                .fontWeight(.medium)
                            Text(step.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.leading, 8)
                    }

                    Button("+ Add Step") {
                        store.addFlowStep(
                            screenID: screen.id,
                            triggerID: trigger.id,
                            title: "Delay",
                            detail: "0.25s"
                        )
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                }
                .padding(10)
                .background(Color.purple.opacity(0.08))
                .cornerRadius(8)
            }
        }
        .padding(14)
        .frame(width: 280)
        .background(Color.gray.opacity(0.12))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.purple.opacity(0.35), lineWidth: 1)
        )
    }
}
