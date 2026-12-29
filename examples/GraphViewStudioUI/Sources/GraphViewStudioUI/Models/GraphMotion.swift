import Foundation
import CoreGraphics
import Observation
import GraphViewStudioDomain

/// Where the nodes of a canvas are shown while they move: at rest, gliding to other places, or pushed by the forces
/// between them. Only the canvas reads it, so a frame does not touch the map.
@MainActor @Observable
final class GraphMotion {
    private(set) var positions: [CGPoint] = []
    /// Whether there are frames to show; whoever shows them calls ``step(at:)`` for each.
    private(set) var isRunning = false

    /// How far the glide has gone, from 0 to 1.
    private(set) var progress = 1.0

    /// The nodes that were not shown before the glide.
    @ObservationIgnored private(set) var arrivals: Set<String> = []
    @ObservationIgnored private(set) var ids: [String] = []
    @ObservationIgnored private var movement = Movement.rest
    /// Where the forces left the nodes, once they have come to rest.
    @ObservationIgnored var settled: (([String: CGPoint]) -> Void)?

    private enum Movement {
        case rest
        case glide(from: [CGPoint], to: [CGPoint], duration: Double, began: Date?)
        case forces(Forces)
    }

    private struct Forces {
        let simulation: OverviewSimulation
        let topology: ForceGraphTopology
        var settings: OverviewForceSettings
        var stepsLeft: Int
    }

    var isSimulating: Bool {
        if case .forces = movement { true } else { false }
    }

    // MARK: Gliding

    /// Takes the nodes to `points`: those that are shown glide from where they are, and the others from `origin`, or
    /// appear in their place without one.
    func show(_ ids: [String], at points: [CGPoint], from origin: CGPoint? = nil, duration: Double = 0.45) {
        guard ids != self.ids || points != positions else {
            movement = .rest
            isRunning = false
            return
        }
        let shown = Dictionary(zip(self.ids, positions), uniquingKeysWith: { first, _ in first })
        let start = zip(ids, points).map { id, point in shown[id] ?? origin ?? point }
        arrivals = shown.isEmpty ? [] : Set(ids).subtracting(shown.keys)
        progress = 1
        self.ids = ids
        if shown.isEmpty || (start == points && arrivals.isEmpty) || duration <= 0 {
            positions = points
            movement = .rest
            isRunning = false
        } else {
            positions = start
            progress = 0
            movement = .glide(from: start, to: points, duration: duration, began: nil)
            isRunning = true
        }
    }

    /// Moves the nodes at rest to where another way of placing them on the screen shows them the same.
    func convert(_ place: (CGPoint) -> CGPoint) {
        positions = positions.map(place)
    }

    // MARK: Forces

    /// Lets `simulation` move the nodes for `steps`, or until it cools down.
    func run(_ simulation: OverviewSimulation, topology: ForceGraphTopology, settings: OverviewForceSettings, steps: Int = .max) {
        ids = topology.ids
        positions = simulation.positions
        movement = .forces(Forces(simulation: simulation, topology: topology, settings: settings, stepsLeft: steps))
        isRunning = !ids.isEmpty
    }

    /// Wakes the forces up, from where the nodes are. The ones in `pinned` do not move.
    func heat(_ heat: Double, topology: ForceGraphTopology, settings: OverviewForceSettings, pinned: Set<Int>) {
        guard topology.ids == ids, !ids.isEmpty else { return }
        if case .forces(var forces) = movement {
            forces.settings = settings
            forces.stepsLeft = .max
            forces.simulation.reheat(heat)
            movement = .forces(forces)
        } else {
            let simulation = OverviewSimulation()
            let places = Dictionary(uniqueKeysWithValues: zip(ids, positions))
            simulation.reset(topology: topology, previous: places)
            for index in pinned { simulation.pin(index, at: positions[index]) }
            simulation.reheat(heat)
            movement = .forces(Forces(simulation: simulation, topology: topology, settings: settings, stepsLeft: .max))
        }
        isRunning = true
    }

    /// Holds the node at `index` at `point`, with the others following it.
    func drag(_ index: Int, to point: CGPoint, topology: ForceGraphTopology, settings: OverviewForceSettings, pinned: Set<Int>) {
        heat(0.25, topology: topology, settings: settings, pinned: pinned)
        guard case .forces(let forces) = movement, positions.indices.contains(index) else { return }
        forces.simulation.pin(index, at: point)
        forces.simulation.alphaTarget = 0.25
        positions[index] = point
    }

    /// Lets go of the node at `index`, which stays where it is if `stays`, and lets the forces cool down.
    func drop(_ index: Int, stays: Bool) {
        guard case .forces(let forces) = movement else { return }
        forces.simulation.alphaTarget = 0
        if !stays { forces.simulation.unpin(index) }
    }

    // MARK: Frames

    /// Shows the frame at `date`.
    func step(at date: Date) {
        switch movement {
        case .rest:
            isRunning = false
        case .glide(let from, let to, let duration, let began):
            let start = began ?? date
            let progress = min(1, max(0, date.timeIntervalSince(start) / duration))
            if progress >= 1 {
                positions = to
                self.progress = 1
                movement = .rest
                isRunning = false
                return
            }
            let eased = progress < 0.5 ? 4 * pow(progress, 3) : 1 - pow(2 - 2 * progress, 3) / 2
            self.progress = eased
            positions = zip(from, to).map {
                CGPoint(x: $0.x + ($1.x - $0.x) * eased, y: $0.y + ($1.y - $0.y) * eased)
            }
            if began == nil { movement = .glide(from: from, to: to, duration: duration, began: start) }
        case .forces(var forces):
            guard forces.simulation.isActive, forces.stepsLeft > 0 else {
                movement = .rest
                isRunning = false
                settled?(Dictionary(uniqueKeysWithValues: zip(ids, positions)))
                return
            }
            forces.simulation.tick(topology: forces.topology, settings: forces.settings)
            forces.stepsLeft -= 1
            movement = .forces(forces)
            positions = forces.simulation.positions
        }
    }

    /// Shows frames as time passes, for as long as there are.
    func play() async {
        let clock = ContinuousClock()
        var next = clock.now
        while isRunning && !Task.isCancelled {
            step(at: Date())
            next = max(clock.now, next.advanced(by: .milliseconds(16)))
            do { try await clock.sleep(until: next, tolerance: .milliseconds(2)) } catch { return }
        }
    }
}
