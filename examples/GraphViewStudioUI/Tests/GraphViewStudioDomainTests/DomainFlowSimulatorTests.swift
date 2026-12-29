import XCTest
@testable import GraphViewStudioDomain

@MainActor
final class DomainFlowSimulatorTests: XCTestCase {
    private func makeSimulator() throws -> (DomainFlowSimulator, home: String, tasks: String, button: String) {
        let function = FlowFunctionReference(
            signature: .init(qualifiedName: "HTTPClient.fetchTasks", inputs: ["limit: Int"], output: "Bool"),
            path: "HTTPClient.swift")
        var design = FlowDesign()
        design.variables = try FlowVariable.parse("loaded = false")
        let home = design.addScreen(named: "Home")
        let tasks = design.addScreen(named: "Tasks")
        design.setStartScreen(home)
        let button = design.addEvent(to: home, title: "Load Tasks", kind: "Button")
        let call = design.addAction(.callFunction(function: function), to: button)
        design.setCall(call, .init(arguments: ["10"], resultVariable: "loaded", stub: "arg1 == 10"))
        let check = design.add(.condition(expression: "loaded"), into: .init(event: button))
        design.add(.action(.openPage(target: tasks, style: .push)), into: .init(event: button, parent: check))
        return (DomainFlowSimulator(design: design, flow: UserFlow().applying(design)), home, tasks, button)
    }

    func testStateFollowsAFiredTriggerUpToItsNavigation() throws {
        let (simulator, home, tasks, button) = try makeSimulator()
        XCTAssertEqual(simulator.screens.map(\.name), ["Home", "Tasks"])
        XCTAssertEqual(simulator.state.status, .idle)
        XCTAssertEqual(simulator.state.screenName, "Home")
        XCTAssertEqual(simulator.state.triggers.map(\.id), [button])
        XCTAssertTrue(simulator.state.path == ["Page · Home"])

        simulator.fire(button)
        XCTAssertEqual(simulator.state.status, .running, "the trigger's actions are queued")
        while simulator.state.inProgress { simulator.step() }

        XCTAssertEqual(simulator.state.status, .idle)
        XCTAssertEqual(simulator.state.screenName, "Tasks")
        XCTAssertEqual(simulator.state.path, ["Page · Home", "Page · Tasks"])
        XCTAssertEqual(simulator.state.variables, ["loaded = true"])
        XCTAssertTrue(simulator.state.trace.contains { $0.message.contains("Tasks") })
        XCTAssertFalse(simulator.state.trace.contains { $0.kind == .error })
        XCTAssertFalse(simulator.state.inProgress)
    }

    func testResetStartsOverAtTheChosenScreen() throws {
        let (simulator, home, _, button) = try makeSimulator()
        simulator.fire(button)
        while simulator.state.inProgress { simulator.step() }

        simulator.reset(startingAt: home)
        XCTAssertEqual(simulator.state.screenName, "Home")
        XCTAssertEqual(simulator.state.variables, ["loaded = false"])
        XCTAssertEqual(simulator.state.time, 0, accuracy: 0.0001)

        // An unknown start leaves the simulation with no screen at all; the window only offers real screens.
        simulator.reset(startingAt: "missing")
        XCTAssertNil(simulator.state.screenName)
        XCTAssertTrue(simulator.state.path.isEmpty)
    }

    func testStopEndsAQueuedRun() throws {
        let (simulator, _, _, button) = try makeSimulator()
        simulator.fire(button)
        XCTAssertTrue(simulator.state.inProgress)
        simulator.stop()
        XCTAssertEqual(simulator.state.status, .cancelled)
        XCTAssertFalse(simulator.state.inProgress)
    }
}
