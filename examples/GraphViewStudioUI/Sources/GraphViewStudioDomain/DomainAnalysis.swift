import Foundation

/// A row of the "Choose What to Map" dialog: a node kind, a module or a relation, with how many it holds.
public struct DomainAnalysisChoice: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let count: Int
}

/// What the user keeps of an analyzed project; what it leaves out is remembered per project.
public struct DomainMapSelection: Equatable, Sendable {
    public var excludedKinds: Set<String> = []
    public var excludedModules: Set<String> = []
    public var excludedRelations: Set<String> = []

    public init(excludedKinds: Set<String> = [], excludedModules: Set<String> = [],
                excludedRelations: Set<String> = []) {
        self.excludedKinds = excludedKinds
        self.excludedModules = excludedModules
        self.excludedRelations = excludedRelations
    }

    public static let everything = DomainMapSelection()

    init(_ selection: MapSelection) {
        self.init(excludedKinds: selection.excludedKinds, excludedModules: selection.excludedModules,
                  excludedRelations: selection.excludedRelations)
    }

    var selection: MapSelection {
        MapSelection(excludedKinds: excludedKinds, excludedModules: excludedModules, excludedRelations: excludedRelations)
    }

    public var includesEverything: Bool { excludedKinds.isEmpty && excludedModules.isEmpty && excludedRelations.isEmpty }
    public var includesPossibleCalls: Bool { !excludedRelations.contains(MapSelection.possibleCalls) }

    public func includesKind(_ id: String) -> Bool { !excludedKinds.contains(id) }
    public func includesModule(_ name: String) -> Bool { !excludedModules.contains(name) }
    public func includesRelation(_ id: String) -> Bool { !excludedRelations.contains(id) }

    public mutating func setKind(_ id: String, included: Bool) { set(&excludedKinds, id, included) }
    public mutating func setModule(_ name: String, included: Bool) { set(&excludedModules, name, included) }
    public mutating func setRelation(_ id: String, included: Bool) { set(&excludedRelations, id, included) }

    private func set(_ excluded: inout Set<String>, _ id: String, _ included: Bool) {
        if included { excluded.remove(id) } else { excluded.insert(id) }
    }
}

/// An analyzed project, offered to the user to choose what to map from it.
public struct DomainAnalysisOffer: Sendable {
    let analysis: ProjectAnalysis

    init(_ analysis: ProjectAnalysis) {
        self.analysis = analysis
    }

    public var title: String { analysis.document.title }
    public var sourceDirectory: String? { analysis.sourceDirectory }
    /// Files, functions, types and so on, in the graph's type order.
    public var kinds: [DomainAnalysisChoice] {
        analysis.kinds.map { DomainAnalysisChoice(id: $0.id, name: $0.name, count: $0.count) }
    }
    public var modules: [DomainAnalysisChoice] {
        analysis.modules.map { DomainAnalysisChoice(id: $0.id, name: $0.name, count: $0.count) }
    }
    public var relations: [DomainAnalysisChoice] {
        analysis.relations.map { DomainAnalysisChoice(id: $0.id, name: $0.name, count: $0.count) }
    }
    /// Where the calls come from; `nil` when they were only estimated from syntax.
    public var callSummary: String? { analysis.callResolution?.summary }
    public var callsVerifiedByCompiler: Bool { analysis.callResolution?.source == .compiler }

    /// How large the map `selection` makes.
    public func totals(for selection: DomainMapSelection) -> (nodes: Int, links: Int) {
        analysis.totals(for: selection.selection)
    }
}
