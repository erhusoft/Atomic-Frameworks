import Foundation
import CoreGraphics

public enum CallMapLayer: Int, CaseIterable, Sendable {
    case publicAPI = 0
    case fastPathTLS = 1
    case updateEngine = 2
    case comparison = 3
    case storageSoA = 4
    case tracingDebug = 5

    public var title: String {
        switch self {
        case .publicAPI: return "Public API"
        case .fastPathTLS: return "TLS Fast Path"
        case .updateEngine: return "Update & Propagation"
        case .comparison: return "Value Comparison"
        case .storageSoA: return "Storage & SoA"
        case .tracingDebug: return "Tracing & Debug"
        }
    }

    public var color: DomainColor {
        switch self {
        case .publicAPI: return DomainColor(red: 0.0, green: 0.478, blue: 1.0)
        case .fastPathTLS: return DomainColor(red: 0.188, green: 0.690, blue: 0.780)
        case .updateEngine: return DomainColor(red: 0.204, green: 0.780, blue: 0.349)
        case .comparison: return DomainColor(red: 1.0, green: 0.584, blue: 0.0)
        case .storageSoA: return DomainColor(red: 0.686, green: 0.322, blue: 0.871)
        case .tracingDebug: return DomainColor(red: 1.0, green: 0.176, blue: 0.333)
        }
    }
}

public enum CallMapMode: Int, Sendable {
    case coreFlow = 0
    case fullFramework = 1
}

public enum CallMapNodeStyle: Int, CaseIterable, Sendable {
    case cards = 0
    case symbols = 1
    case compact = 2

    public var title: String {
        switch self {
        case .cards: "Cards"
        case .symbols: "Symbols"
        case .compact: "Compact"
        }
    }
}

public struct CallMapNode: Equatable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let layer: CallMapLayer
    public let moduleName: String
    public let filePath: String
    public let perfBadge: String
    public let summary: String
    public var position: CGPoint
    public let defaultPosition: CGPoint
    public var colorOverride: DomainColor? = nil
    public var symbolOverride: String? = nil

    public init(
        id: String,
        title: String,
        subtitle: String,
        layer: CallMapLayer,
        moduleName: String,
        filePath: String,
        perfBadge: String,
        summary: String,
        position: CGPoint,
        defaultPosition: CGPoint,
        colorOverride: DomainColor? = nil,
        symbolOverride: String? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.layer = layer
        self.moduleName = moduleName
        self.filePath = filePath
        self.perfBadge = perfBadge
        self.summary = summary
        self.position = position
        self.defaultPosition = defaultPosition
        self.colorOverride = colorOverride
        self.symbolOverride = symbolOverride
    }

    public var color: DomainColor { colorOverride ?? layer.color }

    public var sfSymbolName: String {
        if let symbolOverride { return symbolOverride }
        let lower = (id + " " + title).lowercased()
        if lower.contains("resumable") { return "infinity" }
        if lower.contains("stackbudget") || lower.contains("stack_budget") { return "shield.lefthalf.filled" }
        if lower.contains("propagate") { return "arrow.triangle.branch" }
        if lower.contains("offset") || lower.contains("keypath") { return "scope" }
        if lower.contains("indirect") { return "arrow.triangle.turn.up.right.diamond.fill" }
        if lower.contains("weak") { return "link" }
        switch moduleName {
        case "Root": return "shippingbox.fill"
        case "Attribute", "Public API": return "cube.fill"
        case "Identity": return "tag.fill"
        case "Rule": return "function"
        case "Tracking", "TLS Fast Path": return "bolt.fill"
        case "Graph": return "point.3.connected.trianglepath.dotted"
        case "Update", "Update & Propagation": return "cpu.fill"
        case "Comparison", "Value Comparison": return "equal.circle.fill"
        case "Node": return "memorychip.fill"
        case "Storage", "Storage & SoA": return "cylinder.split.1x2.fill"
        case "Subgraph": return "square.stack.3d.up.fill"
        case "Tree": return "list.bullet.indent"
        case "Tracing", "Tracing & Debug": return "waveform.path.ecg"
        case "Debug": return "ladybug.fill"
        default: return "cube.fill"
        }
    }
}

public struct CallMapEdge: Hashable, Sendable {
    public let from: String
    public let to: String
    public let label: String
    public var sourcePort: String? = nil
    public var targetPort: String? = nil
    /// The id of the type of the link in the map.
    public var typeID = "calls"

    public init(from: String, to: String, label: String, sourcePort: String? = nil, targetPort: String? = nil, typeID: String = "calls") {
        self.typeID = typeID
        self.from = from
        self.to = to
        self.label = label
        self.sourcePort = sourcePort
        self.targetPort = targetPort
    }
}

public enum CallMapSearch {
    public static func matches(_ query: String, nodes: [CallMapNode]) -> Set<String> {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        return Set(nodes.filter {
            $0.title.lowercased().contains(q)
                || $0.subtitle.lowercased().contains(q)
                || $0.filePath.lowercased().contains(q)
                || $0.layer.title.lowercased().contains(q)
        }.map(\.id))
    }
}

public struct CallPathPreset: Sendable {
    public let id: String
    public let title: String
    public let focusNodeID: String?
    public let highlightedNodes: Set<String>
    public let caption: String

    public init(id: String, title: String, focusNodeID: String?, highlightedNodes: Set<String>, caption: String) {
        self.id = id
        self.title = title
        self.focusNodeID = focusNodeID
        self.highlightedNodes = highlightedNodes
        self.caption = caption
    }
}
