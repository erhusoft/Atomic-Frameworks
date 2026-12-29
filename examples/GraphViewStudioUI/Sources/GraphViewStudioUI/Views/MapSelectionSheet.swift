import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// "Choose What to Map": after a folder is analyzed, the user leaves out node kinds, modules or relations and
/// says whether the compiler verifies calls, while the size of the resulting map is kept up to date.
@MainActor
struct MapSelectionSheet: View {
    @Bindable var store: StudioWorkspaceStore
    let regenerating: Bool
    @State private var selection: DomainMapSelection

    init(store: StudioWorkspaceStore, regenerating: Bool) {
        self.store = store
        self.regenerating = regenerating
        _selection = State(wrappedValue: store.mapSelection)
    }

    private var offer: DomainAnalysisOffer? { store.analysisOffer }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let offer {
                Text("Choose What to Map").font(.title3).fontWeight(.semibold)
                Text("“\(offer.title)” was analyzed. Leave out what the map should not show.")
                    .font(.caption).foregroundStyle(.secondary)
                HStack(alignment: .top, spacing: 16) {
                    column("Node kinds", choices: offer.kinds, isOn: { selection.includesKind($0) },
                           set: { selection.setKind($0, included: $1) })
                    column("Modules", choices: offer.modules, isOn: { selection.includesModule($0) },
                           set: { selection.setModule($0, included: $1) })
                    column("Relations", choices: offer.relations, isOn: { selection.includesRelation($0) },
                           set: { selection.setRelation($0, included: $1) })
                }
                .frame(height: 270)
                Toggle("Verify calls with the compiler (builds the package; can be slow)", isOn: $store.verifiesCallsWithCompiler)
                    .font(.caption)
                Text(callsLine(offer)).font(.caption).foregroundStyle(.secondary)
                let totals = offer.totals(for: selection)
                Text("\(totals.nodes) nodes • \(totals.links) links")
                    .font(.callout)
                    .fontWeight(.semibold)
                    .foregroundStyle(totals.nodes > 0 ? (store.isDarkMode ? Color.white : Color.black) : Color.red)
            }
            HStack {
                Spacer()
                Button("Cancel") { store.activeSheet = nil }
                Button(regenerating ? "Regenerate" : "Generate") {
                    store.mapSelection = selection
                    store.adoptAnalysis(selection: selection)
                    store.activeSheet = nil
                }
                .buttonStyle(.borderedProminent)
                .disabled((offer.map { $0.totals(for: selection).nodes } ?? 0) == 0)
            }
        }
        .padding(20)
        .frame(width: 720)
    }

    private func callsLine(_ offer: DomainAnalysisOffer) -> String {
        if let summary = offer.callSummary { return "Calls: \(summary)" }
        let next = store.verifiesCallsWithCompiler ? " (the compiler is used from the next analysis)" : ""
        return "Calls: Estimated from syntax" + next
    }

    private func column(_ title: String, choices: [DomainAnalysisChoice], isOn: @escaping (String) -> Bool,
                        set: @escaping (String, Bool) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 11, weight: .semibold))
            HStack(spacing: 10) {
                Button("All") { for choice in choices { set(choice.id, true) } }.buttonStyle(.plain)
                Button("None") { for choice in choices { set(choice.id, false) } }.buttonStyle(.plain)
            }
            .font(.caption)
            ScrollView {
                if choices.isEmpty {
                    Text("None found").font(.caption).foregroundStyle(.secondary).padding(.top, 4)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(choices) { choice in
                            Toggle(isOn: Binding(
                                get: { isOn(choice.id) },
                                set: { set(choice.id, $0) }
                            )) {
                                HStack {
                                    Text(choice.name).lineLimit(1)
                                    Spacer(minLength: 4)
                                    Text("\(choice.count)").foregroundStyle(.secondary).monospacedDigit()
                                }
                            }
                            .toggleStyle(.checkbox)
                            .font(.caption)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(10)
        .background(store.studioPanelColor)
        .cornerRadius(8)
    }
}
