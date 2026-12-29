import Foundation

public struct FlowVariable: Codable, Equatable, Sendable {
    public let name: String
    public let expression: String

    public static let reservedNames: Set<String> = [
        "true", "false", "null", "loopIndex", "loopValue", "timerTick", "dragX", "dragY", "scrollX", "scrollY",
        "arg1", "arg2", "arg3", "arg4", "arg5", "arg6", "arg7", "arg8", "arg9",
    ]

    public static func isValidName(_ name: String) -> Bool {
        FlowExpression.isIdentifier(name) && !reservedNames.contains(name)
            && !(name.hasPrefix("arg") && Int(name.dropFirst(3)) != nil)
    }

    public static func parse(_ source: String) throws -> [FlowVariable] {
        guard source.utf8.count <= 32_768 else { throw FlowExpressionError("Variables exceed 32,768 bytes.") }
        let variables = try source.split(whereSeparator: \.isNewline).compactMap { line -> FlowVariable? in
            let line = line.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { return nil }
            let parts = line.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2 else { throw FlowExpressionError("Use one name = expression per line.") }
            return FlowVariable(name: parts[0].trimmingCharacters(in: .whitespaces),
                                expression: parts[1].trimmingCharacters(in: .whitespaces))
        }
        _ = try initialValues(variables)
        return variables
    }

    static func initialValues(_ definitions: [FlowVariable]) throws -> [String: FlowValue] {
        var values: [String: FlowValue] = [:]
        for definition in definitions {
            guard isValidName(definition.name) else {
                throw FlowExpressionError("Invalid or reserved variable name “\(definition.name)”.")
            }
            guard values[definition.name] == nil else {
                throw FlowExpressionError("Variable “\(definition.name)” is already defined.")
            }
            do {
                values[definition.name] = try FlowExpression.evaluate(definition.expression, variables: values)
            } catch {
                throw FlowExpressionError("\(definition.name): \(error.localizedDescription)")
            }
        }
        return values
    }
}

public struct FlowCallSettings: Codable, Equatable, Sendable {
    public var arguments: [String]?
    public var resultVariable: String?
    public var stub: String?

    public init(arguments: [String]? = nil, resultVariable: String? = nil, stub: String? = nil) {
        self.arguments = arguments
        self.resultVariable = resultVariable
        self.stub = stub
    }

    /// The expression of the parameter at `index`; empty while it has none.
    public func argument(_ index: Int) -> String {
        guard let arguments, arguments.indices.contains(index) else { return "" }
        return arguments[index]
    }

    /// Sets the expression of one parameter, keeping the others in their places.
    public mutating func setArgument(_ index: Int, _ expression: String) {
        var values = arguments ?? []
        if values.count <= index { values += Array(repeating: "", count: index + 1 - values.count) }
        values[index] = expression
        while values.last?.isEmpty == true { values.removeLast() }
        arguments = values.isEmpty ? nil : values
    }
}

public struct FlowTriggerSettings: Codable, Equatable, Sendable {
    public var timerInterval: Double?
    public var timerRepeats: Bool?

    public init(timerInterval: Double? = nil, timerRepeats: Bool? = nil) {
        self.timerInterval = timerInterval
        self.timerRepeats = timerRepeats
    }

    public var interval: Double { timerInterval ?? 1 }
    public var repeats: Bool { timerRepeats ?? true }
}

public enum FlowAnimationCurve: String, Codable, CaseIterable, Sendable {
    case linear, easeIn, easeOut, easeInOut, spring

    public var title: String {
        switch self {
        case .linear: "Linear"
        case .easeIn: "Ease In"
        case .easeOut: "Ease Out"
        case .easeInOut: "Ease In Out"
        case .spring: "Spring"
        }
    }
}

extension FlowDesign {
    public mutating func setCall(_ id: String, _ settings: FlowCallSettings?) {
        guard let index = nodes.firstIndex(where: { $0.id == id }), nodes[index].action?.kind == .callFunction else { return }
        nodes[index].call = settings == .init() ? nil : settings
    }

    public mutating func setDelayExpression(_ id: String, _ expression: String) {
        guard let index = nodes.firstIndex(where: { $0.id == id }), case .delay = nodes[index].content else { return }
        if let seconds = Double(expression), seconds.isFinite, seconds >= 0 {
            nodes[index].content = .delay(seconds: seconds)
            nodes[index].delayExpression = nil
        } else {
            nodes[index].delayExpression = expression.isEmpty ? nil : expression
        }
    }

    public mutating func setTrigger(_ id: String, _ settings: FlowTriggerSettings) {
        guard let index = events.firstIndex(where: { $0.id == id }) else { return }
        events[index].input = settings == .init() ? nil : settings
    }
}

