import Foundation
import Observation

/// A trigger the simulation can fire on the active screen.
public struct DomainSimTrigger: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let kind: String
    public let disabled: Bool

    /// Whether firing it takes a drag or scroll displacement.
    public var takesOffset: Bool { kind == "onDrag" || kind == "onScroll" }
    /// Timers fire when the virtual clock reaches them, not when chosen.
    public var isTimer: Bool { kind == "onTimer" }
}

public struct DomainSimTraceEntry: Identifiable, Equatable, Sendable {
    public enum Kind: String, Sendable { case event, action, logic, clock, error }
    public let id: Int
    public let time: Double
    public let message: String
    public let kind: Kind
}

/// Everything the simulator window shows, replaced after every step.
public struct DomainSimState: Equatable, Sendable {
    public enum Status: String, Sendable { case idle, running, waiting, failed, cancelled }

    public let status: Status
    public let time: Double
    public let screenName: String?
    /// The screens gone through, outermost first, each as `Page · Name`.
    public let path: [String]
    public let variables: [String]
    public let trace: [DomainSimTraceEntry]
    public let alert: String?
    public let triggers: [DomainSimTrigger]
    public let nextTimer: Double?
    public let animationsActive: Bool

    /// Whether there is queued work to step through or wait for.
    public var inProgress: Bool { status == .running || status == .waiting }
}

/// Runs a planned interaction on a virtual clock; the studio's simulator window drives it.
@MainActor
@Observable
public final class DomainFlowSimulator {
    /// Where a run starts: the project's own start screen (`id == nil`) or a chosen one.
    public struct Screen: Identifiable, Equatable, Sendable {
        public let id: String?
        public let name: String
    }

    public private(set) var state: DomainSimState
    public let screens: [Screen]

    private var simulator: FlowSimulator
    private let flow: UserFlow

    init(design: FlowDesign, flow: UserFlow) {
        let simulator = FlowSimulator(design: design, flow: flow)
        self.flow = flow
        screens = flow.screens.map { Screen(id: $0.id, name: $0.name) }
        state = Self.read(simulator)
        self.simulator = simulator
    }

    private static func read(_ simulator: FlowSimulator) -> DomainSimState {
        DomainSimState(
            status: DomainSimState.Status(rawValue: simulator.status.rawValue) ?? .idle,
            time: simulator.time,
            screenName: simulator.screenName,
            path: simulator.navigation.map { "\($0.presentation.rawValue.capitalized) · \(simulator.name(of: $0.id))" },
            variables: simulator.variables.keys.sorted().map { "\($0) = \(simulator.variables[$0]?.description ?? "")" },
            trace: simulator.trace.enumerated().map { index, entry in
                DomainSimTraceEntry(id: index, time: entry.time, message: entry.message,
                                    kind: Self.kind(entry.kind))
            },
            alert: simulator.alert,
            triggers: simulator.availableTriggers.map {
                DomainSimTrigger(id: $0.id, title: $0.title, kind: $0.kind, disabled: $0.presentation?.disabled == true)
            },
            nextTimer: simulator.nextTimer,
            animationsActive: simulator.activeAnimations > 0
        )
    }

    private func refresh() { state = Self.read(simulator) }

    public func reset(startingAt screenID: String? = nil) {
        simulator.reset(startingAt: screenID)
        refresh()
    }

    public func fire(_ triggerID: String, offset: (x: Double, y: Double)? = nil) {
        let input: FlowSimulator.Input = offset.map { .offset(x: $0.x, y: $0.y) } ?? .none
        simulator.fire(triggerID, input: input)
        refresh()
    }

    /// Runs one queued action; when waiting on the clock, first moves the clock to what it waits for.
    public func step() {
        if simulator.status == .waiting { simulator.advanceToNextWork() } else { simulator.step() }
        refresh()
    }

    public func advanceToNextTimer() {
        simulator.advanceToNextTimer()
        refresh()
    }

    public func stop() {
        simulator.cancel()
        refresh()
    }

    public func dismissAlert() {
        simulator.clearAlert()
        refresh()
    }

    private static func kind(_ kind: FlowSimulator.Trace.Kind) -> DomainSimTraceEntry.Kind {
        switch kind {
        case .event: .event
        case .action: .action
        case .logic: .logic
        case .clock: .clock
        case .error: .error
        }
    }
}
