import CoreGraphics
import Testing
@testable import GraphViewStudioDomain

/// The Flow diagram as the user edits it: cards moved, links drawn and library items dropped.
struct FlowDiagramTests {
    /// Login leads to Home, whose button has a condition with a step in each branch.
    private struct Fixture {
        var design = FlowDesign()
        let login: String, home: String, submit: String, push: String
        let tap: String, condition: String, inner: String, last: String

        init() {
            login = design.addScreen(named: "Login")
            home = design.addScreen(named: "Home")
            submit = design.addEvent(to: login, title: "Sign in", kind: "Button")
            push = design.addLink(from: submit, to: home)!
            tap = design.addEvent(to: home, title: "Button \"New\"", kind: "Button")
            condition = design.add(.condition(expression: "ok"), into: .init(event: tap))
            inner = design.add(.action(.showAlert(title: "Yes")), into: .init(event: tap, parent: condition))
            design.add(.action(.showAlert(title: "No")), into: .init(event: tap, parent: condition, branch: .otherwise))
            last = design.addAction(.openPage(target: nil, style: .push), to: tap)
            design.startScreen = login
        }

        func diagram(_ positions: [String: CGPoint] = [:]) -> DomainUserFlow {
            DomainUserFlow(flow: UserFlow().applying(design), design: design, hidingSourceOf: [], positions: positions)
        }
    }

    private func item(_ id: String) throws -> FlowLibraryItem { try #require(FlowLibrary.item(id: id)) }

    private func middle(_ id: String, in flow: DomainUserFlow) throws -> CGPoint {
        let events = flow.screens.flatMap(\.events)
        let frame = try #require(events.first { $0.id == id }?.frame ?? events.flatMap(\.steps).first { $0.id == id }?.frame
            ?? flow.screens.first { $0.id == id }?.frame)
        return CGPoint(x: frame.midX, y: frame.midY)
    }

    @Test func aMovedCardTakesItsRowsAndTheEndsOfItsLinks() throws {
        let fixture = Fixture()
        let flow = fixture.diagram()
        let moved = flow.moving(fixture.home, by: CGSize(width: 30, height: 200))
        let before = try #require(flow.screens.first { $0.id == fixture.home })
        let after = try #require(moved.screens.first { $0.id == fixture.home })
        #expect(after.frame == before.frame.offsetBy(dx: 30, dy: 200))
        #expect(after.events[0].frame == before.events[0].frame.offsetBy(dx: 30, dy: 200))
        #expect(after.events[0].steps.map(\.frame) == before.events[0].steps.map { $0.frame.offsetBy(dx: 30, dy: 200) })
        let link = try #require(moved.links.first { $0.step == fixture.push })
        #expect(link.target == CGPoint(x: after.frame.minX, y: after.frame.minY + 26))
        #expect(link.source == flow.links.first { $0.step == fixture.push }?.source)
        #expect(moved.size.height >= after.frame.maxY)
        // Built with its place, it is the same.
        let kept = fixture.diagram([fixture.home: after.frame.origin])
        #expect(kept.screens.first { $0.id == fixture.home }?.frame == after.frame)
        #expect(kept.links.map(\.target) == moved.links.map(\.target))
    }

    @Test func aCardPastTheTopLeftCornerStaysInsideWhatIsDrawn() throws {
        let fixture = Fixture()
        let moved = fixture.diagram().moving(fixture.login, by: CGSize(width: -900, height: -300))
        // During the drag nothing else moves under the pointer.
        #expect(moved.origin == .zero)
        let corner = try #require(moved.screens.first { $0.id == fixture.login }?.frame.origin)
        let kept = fixture.diagram([fixture.login: corner])
        #expect(kept.origin.x < corner.x && kept.origin.y < corner.y)
        #expect(kept.origin.x + kept.size.width >= kept.screens.map(\.frame.maxX).max()!)
    }

    @Test func thePointerFindsRowsCardsAndPorts() throws {
        let fixture = Fixture()
        let flow = fixture.diagram()
        let card = try #require(flow.screens.first { $0.id == fixture.home }?.frame)
        #expect(flow.item(at: CGPoint(x: card.midX, y: card.minY + 10)) == fixture.home)
        let tap = try middle(fixture.tap, in: flow)
        #expect(flow.item(at: tap) == fixture.tap)
        let inner = try middle(fixture.inner, in: flow)
        #expect(flow.item(at: inner) == fixture.inner)
        // The space left of an indented row is its own.
        #expect(flow.item(at: CGPoint(x: card.minX + 2, y: inner.y)) == fixture.inner)
        #expect(flow.item(at: CGPoint(x: card.maxX + 50, y: inner.y)) == nil)
        for id in [fixture.tap, fixture.last] {
            let port = try #require(flow.port(of: id))
            #expect(port.x == card.maxX)
            #expect(flow.port(near: CGPoint(x: port.x + 6, y: port.y + 3), reach: 11) == id)
        }
        // An alert opens no screen.
        #expect(flow.port(of: fixture.inner) == nil)
        #expect(flow.port(near: CGPoint(x: card.midX, y: inner.y), reach: 11) == nil)
        #expect(flow.place(of: fixture.inner) == .init(screen: fixture.home, event: fixture.tap, step: fixture.inner))
    }

    @Test func libraryItemsGoWhereTheyFit() throws {
        let fixture = Fixture()
        let flow = fixture.diagram()
        let blank = CGPoint(x: 5, y: 5)
        let tap = try middle(fixture.tap, in: flow), inner = try middle(fixture.inner, in: flow)
        let condition = try middle(fixture.condition, in: flow), last = try middle(fixture.last, in: flow)
        let card = try #require(flow.screens.first { $0.id == fixture.home }?.frame)
        let header = CGPoint(x: card.midX, y: card.minY + 10)

        let screen = try item("screen.blank"), trigger = try item("trigger.onAppear"), alert = try item("action.showAlert")
        #expect(flow.dropTarget(for: screen, at: blank) == .canvas(blank))
        #expect(flow.dropTarget(for: trigger, at: blank) == nil)
        #expect(flow.dropTarget(for: alert, at: blank) == nil)
        #expect(flow.dropTarget(for: trigger, at: header) == .screen(fixture.home))
        #expect(flow.dropTarget(for: trigger, at: tap) == .event(fixture.tap))
        #expect(flow.dropTarget(for: alert, at: header) == .screen(fixture.home))
        #expect(flow.dropTarget(for: alert, at: tap) == .event(fixture.tap))
        #expect(flow.dropTarget(for: alert, at: condition) == .step(fixture.condition))
        #expect(flow.dropTarget(for: alert, at: inner) == .step(fixture.condition))
        #expect(flow.dropTarget(for: alert, at: last) == .event(fixture.tap))
        let otherwise = FlowDesign.elseID(of: fixture.condition)
        let branch = try middle(otherwise, in: flow)
        #expect(flow.dropTarget(for: alert, at: branch) == .step(otherwise))
    }

    @Test func aLinkPointsAStepAtAScreenOrGivesATriggerOne() throws {
        var fixture = Fixture()
        let pointed = fixture.design.connect(fixture.last, to: fixture.login)
        #expect(pointed == fixture.last)
        #expect(fixture.design.action(fixture.last)?.target == fixture.login)
        // It already leads there, and an alert leads nowhere.
        let again = fixture.design.connect(fixture.last, to: fixture.login)
        let alert = fixture.design.connect(fixture.inner, to: fixture.login)
        #expect(again == nil && alert == nil)
        let connected = fixture.design.connect(fixture.tap, to: fixture.home)
        let added = try #require(connected)
        #expect(fixture.design.action(added)?.target == fixture.home)
        let repeated = fixture.design.connect(fixture.tap, to: fixture.home)
        #expect(repeated == nil)
    }

    @Test func aTriggerGivenAnotherKindKeepsTheTitleTheUserWrote() {
        var fixture = Fixture()
        fixture.design.changeKind(of: fixture.tap, to: "onDrag")
        fixture.design.changeKind(of: fixture.submit, to: "onDrag")
        #expect(fixture.design.events.map(\.title) == ["Sign in", "Drag"])
        #expect(fixture.design.events.map(\.kind) == ["onDrag", "onDrag"])
    }

    @Test func theDiagramTellsWhatIsPlannedDisabledCollapsedAndCommented() throws {
        var fixture = Fixture()
        fixture.design.toggleDisabled(fixture.condition)
        fixture.design.toggleCollapsed(FlowDesign.elseID(of: fixture.condition))
        fixture.design.setComment(fixture.tap, "why")
        let flow = fixture.diagram()
        #expect(flow.screens.allSatisfy { $0.isPlanned })
        let event = try #require(flow.screens.flatMap(\.events).first { $0.id == fixture.tap })
        #expect(event.isPlanned && event.comment == "why" && !event.isDisabled)
        let steps = Dictionary(uniqueKeysWithValues: event.steps.map { ($0.id, $0) })
        #expect(steps[fixture.condition]?.isDisabled == true && steps[fixture.condition]?.isCollapsed == false)
        #expect(steps[fixture.inner]?.isDisabled == true)
        let otherwise = try #require(steps[FlowDesign.elseID(of: fixture.condition)])
        #expect(otherwise.isBranch && otherwise.isCollapsed)
        #expect(steps[fixture.last]?.takesTarget == true && steps[fixture.last]?.hasTarget == false)
        #expect(event.steps.count == 4)
        // No launch of the code reaches the chosen start: the plan has its own arrow.
        #expect(flow.links.filter(\.isChosenStart).map(\.to) == [fixture.login])
        #expect(flow.summary == "2 screens · 1 transition · 5 planned · starts at Login")
    }

    @Test func aNewCardFindsAFreePlace() throws {
        let fixture = Fixture()
        let flow = fixture.diagram()
        let login = try #require(flow.screens.first { $0.id == fixture.login }?.frame)
        let place = flow.freeOrigin(for: login.size, near: login.origin)
        #expect(!flow.screens.contains { $0.frame.intersects(CGRect(origin: place, size: login.size)) })
        #expect(flow.freeOrigin(for: login.size, near: login.origin, ignoring: fixture.login) == login.origin)
    }
}
