import Foundation
import GraphViewStudioDomain
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// The inspector of the Flow mode: edits the selected planned screen, trigger or step, and the project's variables
/// and prefabs. What comes from the code is shown as read-only.
@MainActor
struct FlowInspectorView: View {
    @Bindable var store: StudioWorkspaceStore

    private var design: FlowDesign { store.flowDesign }
    private var flow: DomainUserFlow { store.userFlow }

    private var selectedStep: FlowDesign.Node? { store.flowSelectedStep.flatMap { design.node($0) } }
    private var selectedBranch: FlowDesign.Container? {
        store.flowSelectedStep.flatMap { FlowDesign.owner(ofBranch: $0) == nil ? nil : design.container(into: $0) }
    }
    private var plannedEvent: FlowDesign.Event? {
        store.flowSelectedEvent.flatMap { id in design.events.first { $0.id == id } }
    }
    /// The selected trigger as the diagram shows it, planned or written in the code.
    private var shownEvent: DomainUserFlow.Event? {
        guard let id = store.flowSelectedEvent else { return nil }
        return flow.screens.flatMap(\.events).first { $0.id == id }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if store.flowSelectedStep != nil, let event = shownEvent { trail(to: event) }
                if let step = selectedStep {
                    stepEditor(step)
                } else if let selectedBranch {
                    branchEditor(selectedBranch)
                } else if store.flowSelectedStep != nil, let source = flowStep(store.flowSelectedStep!) {
                    sourceStep(source)
                } else if let event = shownEvent {
                    eventEditor(event)
                } else if let screen = flow.screens.first(where: { $0.id == store.flowSelectedScreen }) {
                    screenEditor(screen)
                } else {
                    hint("Select a screen, a trigger or a step to edit it.", symbol: "point.3.connected.trianglepath.dotted")
                }
                Divider()
                projectEditor
            }
            .padding(14)
        }
    }

    // MARK: Screen

    private func screenEditor(_ screen: DomainUserFlow.Screen) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionTitle(screen.name, symbol: "macwindow")
            Text(screen.isPlanned ? "Planned screen" : "Screen").font(.caption).foregroundStyle(.secondary)
            tabs("Info", "Triggers · \(screen.events.count)", "Actions · \(screen.events.map(actionCount).reduce(0, +))")
            switch store.flowDetailsTab {
            case .info: screenInfo(screen)
            case .triggers: screenTriggers(screen)
            case .actions: screenActions(screen)
            }
        }
        .panel(store.studioPanelColor)
    }

    @ViewBuilder
    private func screenInfo(_ screen: DomainUserFlow.Screen) -> some View {
        if screen.isPlanned {
            field("Name") {
                TextField("Name", text: screenName(screen.id))
                    .textFieldStyle(.roundedBorder)
            }
        } else {
            LabeledContent("From code") { Text(screen.module ?? "—").lineLimit(1) }
        }
        Toggle("Start screen", isOn: Binding(
            get: { design.startScreen == screen.id },
            set: { on in store.editFlow { $0.setStartScreen(on ? screen.id : nil) } }
        ))
        if flow.links.contains(where: { $0.kind == .launch && $0.to == screen.id }) {
            Text("The app can start here.").font(.caption).foregroundStyle(.secondary)
        }
        routes("Leads to", flow.links.filter { $0.from == screen.id }, empty: "No trigger of this screen leads to another.",
               screen: \.to)
        routes("Reached from", flow.links.filter { $0.to == screen.id && $0.from != nil }, empty: "No trigger leads here.",
               screen: { $0.from ?? "" })
        if screen.isPlanned {
            Button("Delete Screen", role: .destructive) { store.removeFlowItem(screen.id) }
                .controlSize(.small)
        }
    }

    /// The links of a screen or a trigger, each a button that selects the screen at its other end.
    private func routes(_ title: String, _ links: [DomainUserFlow.Link], empty: String,
                        screen: @escaping (DomainUserFlow.Link) -> String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(title) · \(links.count)").font(.caption).foregroundStyle(.secondary)
            if links.isEmpty { Text(empty).font(.caption).foregroundStyle(.secondary) }
            ForEach(links) { link in
                let id = screen(link)
                Button {
                    store.showFlowScreen(id)
                } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(route(link, to: id)).font(.system(size: 11, weight: .medium)).lineLimit(1)
                            .foregroundStyle(store.isDarkMode ? Color.white : Color.black)
                        Text(([link.kind.rawValue] + [link.label].compactMap { $0 }).joined(separator: " · "))
                            .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .help("Select this screen in the flow")
            }
        }
    }

    /// `Sign in → Home` for a way out, `Login · Sign in` for a way in.
    private func route(_ link: DomainUserFlow.Link, to screen: String) -> String {
        let name = flow.screens.first { $0.id == screen }?.name ?? "?"
        let event = flow.screens.flatMap(\.events).first { $0.id == link.event }?.title ?? "?"
        return screen == link.to ? "\(event) → \(name)" : "\(name) · \(event)"
    }

    @ViewBuilder
    private func screenTriggers(_ screen: DomainUserFlow.Screen) -> some View {
        if screen.events.isEmpty {
            Text("None yet: nothing here reacts to the user.").font(.caption).foregroundStyle(.secondary)
        }
        ForEach(TriggerGroup.allCases, id: \.self) { group in
            let events = screen.events.filter { TriggerGroup($0) == group }
            if !events.isEmpty {
                Text(group.rawValue).font(.caption).foregroundStyle(.secondary)
                ForEach(events) { event in triggerRow(event) }
            }
        }
        Menu {
            ForEach(FlowDesign.eventKinds, id: \.self) { kind in
                Button(FlowDesign.defaultTitle(for: kind)) {
                    var added: String?
                    store.editFlow { added = $0.addEvent(to: screen.id, title: FlowDesign.defaultTitle(for: kind), kind: kind) }
                    if let added {
                        store.selectFlow(id: added)
                        store.flowDetailsTab = .triggers
                    }
                }
            }
        } label: {
            Label("Add Trigger", systemImage: "plus")
        }
        .controlSize(.small)
    }

    private func triggerRow(_ event: DomainUserFlow.Event) -> some View {
        let actions = actionCount(event)
        return Button {
            store.selectFlow(id: event.id)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: FlowCanvasView.eventIcon(event.kind)).foregroundStyle(event.isPlanned ? .pink : .green)
                Text(event.title).lineLimit(1).foregroundStyle(store.isDarkMode ? Color.white : Color.black)
                Spacer(minLength: 0)
                Text([event.isPlanned ? "Planned" : nil, actions > 0 ? "\(actions)" : nil].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
        .help("Open \(event.title)")
    }

    /// Every trigger with its planned steps and a menu that adds to it.
    @ViewBuilder
    private func screenActions(_ screen: DomainUserFlow.Screen) -> some View {
        if screen.events.isEmpty {
            Text("Add a trigger first: actions run when a trigger fires.").font(.caption).foregroundStyle(.secondary)
        }
        ForEach(screen.events) { event in
            triggerRow(event)
            stepList(of: event.id, screen: screen.id)
                .padding(.leading, 8)
        }
    }

    /// The planned steps of a trigger, at any depth.
    private func actionCount(_ event: DomainUserFlow.Event) -> Int { design.nodes.filter { $0.event == event.id }.count }

    private func tabs(_ titles: String...) -> some View {
        Picker("Details", selection: $store.flowDetailsTab) {
            ForEach(Array(zip(FlowDetailsTab.allCases, titles)), id: \.0) { tab, title in
                Text(title).tag(tab)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    /// Back from a step to the trigger that runs it, and to its screen.
    private func trail(to event: DomainUserFlow.Event) -> some View {
        HStack(spacing: 5) {
            if let screen = flow.screens.first(where: { $0.id == store.flowSelectedScreen }) {
                Button(screen.name) { store.selectFlow(id: screen.id) }
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            Button(event.title) {
                store.selectFlow(id: event.id)
                store.flowDetailsTab = .actions
            }
            .lineLimit(1)
        }
        .buttonStyle(.plain)
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    // MARK: Trigger

    private func eventEditor(_ event: DomainUserFlow.Event) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionTitle(event.title, symbol: FlowCanvasView.eventIcon(event.kind))
            Text((event.isPlanned ? "Planned trigger · " : "Trigger · ") + event.kind).font(.caption).foregroundStyle(.secondary)
            tabs("Info", "Trigger", "Actions · \(actionCount(event))")
            switch store.flowDetailsTab {
            case .info: eventInfo(event)
            case .triggers: eventTrigger(event)
            case .actions: stepList(of: event.id, screen: store.flowSelectedScreen ?? "")
            }
        }
        .panel(store.studioPanelColor)
    }

    @ViewBuilder
    private func eventInfo(_ event: DomainUserFlow.Event) -> some View {
        Text(Self.summary(ofTrigger: event.kind)).font(.caption).foregroundStyle(.secondary)
        routes("Leads to", flow.links.filter { $0.event == event.id }, empty: "No other screen.", screen: \.to)
        if event.isPlanned {
            presentationRows(event.id)
        } else {
            Button("Open in Tree") { store.openFlowEventInTree(event.id) }
                .controlSize(.small)
        }
        if let screen = flow.screens.first(where: { $0.id == store.flowSelectedScreen }) {
            Button("Screen: \(screen.name)") { store.selectFlow(id: screen.id) }
                .controlSize(.small)
        }
    }

    @ViewBuilder
    private func eventTrigger(_ event: DomainUserFlow.Event) -> some View {
        if let planned = plannedEvent {
            field("Title") {
                TextField("Title", text: eventString(planned.id, \.title))
                    .textFieldStyle(.roundedBorder)
            }
            Picker("Kind", selection: Binding(
                get: { planned.kind }, set: { kind in store.editFlow { _ = $0.changeKind(of: planned.id, to: kind) } }
            )) {
                ForEach(FlowDesign.eventKinds, id: \.self) { Text($0).tag($0) }
            }
            if planned.kind == "onTimer" {
                timerEditor(planned)
            }
            HStack {
                Button("Duplicate") { store.duplicateFlowItem(event.id) }
                Button("Delete Trigger", role: .destructive) { store.removeFlowItem(event.id) }
            }
            .controlSize(.small)
        } else {
            LabeledContent("Title") { Text(event.title).lineLimit(2) }
            LabeledContent("Kind") { Text(event.kind) }
            Text("Written in the code: only steps planned on it can be changed.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    /// When a trigger runs.
    private static func summary(ofTrigger kind: String) -> String {
        switch kind {
        case "Button": "Runs when the user taps it."
        case "onTapGesture": "Runs when the user taps the view."
        case "onLongPressGesture": "Runs when the user presses and holds the view."
        case "onDrag": "Runs with dragX and dragY displacement in points."
        case "onScroll": "Runs with scrollX and scrollY displacement in points."
        case "onTimer": "Runs on the configured interval with a one-based timerTick."
        case "onAppear": "Runs when the view appears."
        case "onDisappear": "Runs when the view disappears."
        case "task": "Runs as an async task when the view appears; cancelled when it disappears."
        case "refreshable": "Runs when the user pulls to refresh."
        case "onSubmit", "onCommit": "Runs when the user submits the field."
        case "onChange": "Runs when the value it watches changes."
        case "onReceive": "Runs when its publisher sends a value."
        case "onOpenURL": "Runs when the app is asked to open a URL."
        case "onHover": "Runs when the pointer enters or leaves the view."
        case "onDelete": "Runs when the user deletes rows."
        case "onMove": "Runs when the user moves rows."
        case "NavigationLink": "Shows its destination when the user taps the link."
        case "sheet": "Shows its content as a sheet while its condition holds."
        case "fullScreenCover": "Shows its content over the whole screen while its condition holds."
        case "popover": "Shows its content in a popover while its condition holds."
        case "navigationDestination": "Builds the screen for a value pushed on the navigation stack."
        case "IBAction": "Runs when the control it is connected to sends its action."
        default: "Runs on a UI event."
        }
    }

    private func presentationRows(_ id: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            field("Comment") {
                CommentField(value: design.presentation(of: id)?.comment ?? "") { text in store.editFlow { $0.setComment(id, text) } }
                    .id(id)
            }
            Toggle("Disabled", isOn: Binding(
                get: { design.presentation(of: id)?.disabled ?? false },
                set: { _ in store.toggleFlowItemDisabled(id) }
            ))
        }
    }

    private func timerEditor(_ event: FlowDesign.Event) -> some View {
        let interval = event.input?.interval ?? 1
        let repeats = event.input?.repeats ?? true
        return VStack(alignment: .leading, spacing: 7) {
            field("Every (seconds)") {
                SecondsField(value: interval.trimmed) { text in
                    guard let seconds = Double(text), seconds.isFinite, seconds >= 0 else { return }
                    store.editFlow { $0.setTrigger(event.id, FlowTriggerSettings(timerInterval: seconds, timerRepeats: repeats)) }
                }
                .id(event.id)
            }
            Toggle("Repeats", isOn: Binding(
                get: { repeats },
                set: { value in store.editFlow { $0.setTrigger(event.id, FlowTriggerSettings(timerInterval: interval, timerRepeats: value)) } }
            ))
        }
    }

    // MARK: Steps

    /// All the trigger's steps, each branch indented under the step that holds it.
    private func stepList(of event: String, screen: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionTitle("Steps", symbol: "list.bullet.indent")
            ForEach(design.outline(of: event)) { row in
                Group {
                    if let step = row.step {
                        stepRow(step, screen: screen)
                    } else if let branch = row.branch {
                        Button {
                            store.selectFlow(screen: screen, event: event, step: row.id)
                        } label: {
                            Text(Self.title(of: branch)).font(.caption2).foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.leading, CGFloat(min(row.depth, 6) * 14))
            }
            addStepMenu(into: FlowDesign.Container(event: event))
        }
    }

    /// The steps directly in one branch, with a menu that adds to it.
    private func branchSection(_ title: String, _ container: FlowDesign.Container) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            ForEach(design.children(of: container), id: \.id) { step in
                stepRow(step, screen: store.flowSelectedScreen ?? "")
            }
            addStepMenu(into: container)
        }
    }

    private func addStepMenu(into container: FlowDesign.Container) -> some View {
        Menu {
            ForEach(FlowLibrary.items.filter { $0.stepContent != nil }, id: \.id) { item in
                Button(item.title) {
                    guard let content = item.stepContent else { return }
                    store.editFlow { _ = $0.add(content, into: container) }
                }
            }
        } label: {
            Label("Add Step", systemImage: "plus")
        }
        .controlSize(.small)
    }

    /// The Else or On Complete branch selected on the diagram.
    private func branchEditor(_ container: FlowDesign.Container) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionTitle(Self.title(of: container.branch), symbol: "arrow.triangle.branch")
            branchSection("Steps", container)
        }
        .panel(store.studioPanelColor)
    }

    private static func title(of branch: FlowDesign.Branch) -> String {
        switch branch {
        case .then: "Then"
        case .otherwise: "Else"
        case .onComplete: "On Complete"
        }
    }

    private func stepRow(_ step: FlowDesign.Node, screen: String) -> some View {
        Button {
            store.selectFlow(screen: screen, event: step.event, step: step.id)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol(for: step)).foregroundStyle(.purple)
                Text(title(for: step)).lineLimit(1).foregroundStyle(store.isDarkMode ? Color.white : Color.black)
                    .layoutPriority(1)
                Spacer(minLength: 0)
                if step.presentation?.disabled == true {
                    Image(systemName: "pause.circle").foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 3)
            .padding(.horizontal, 5)
            .background(store.flowSelectedStep == step.id ? Color.purple.opacity(0.16) : Color.clear)
            .cornerRadius(5)
        }
        .buttonStyle(.plain)
    }

    private func stepEditor(_ step: FlowDesign.Node) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionTitle(title(for: step), symbol: symbol(for: step))
            switch step.content {
            case .action(let action): actionEditor(step, action: action)
            case .condition(let expression):
                field("Condition") { expressionField(expression) { text in store.editFlow { $0.setContent(step.id, .condition(expression: text)) } } }
            case .delay(let seconds):
                field("Seconds, or an expression") {
                    SecondsField(value: step.delayExpression ?? seconds.trimmed) { text in
                        guard !text.isEmpty else { return }
                        store.editFlow { $0.setDelayExpression(step.id, text) }
                    }
                    .id(step.id)
                }
            case .loop(let expression):
                field("Times, or a list") { expressionField(expression) { text in store.editFlow { $0.setContent(step.id, .loop(expression: text)) } } }
            case .animate(let duration, let curve):
                field("Duration") { expressionField(duration) { text in store.editFlow { $0.setContent(step.id, .animate(duration: text, curve: curve)) } } }
                Picker("Curve", selection: Binding(
                    get: { curve }, set: { value in store.editFlow { $0.setContent(step.id, .animate(duration: duration, curve: value)) } }
                )) {
                    ForEach(FlowAnimationCurve.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
            if step.content.holdsSteps {
                Divider()
                branchSection(step.content.secondaryBranch == .otherwise ? "Then" : "Steps",
                              FlowDesign.Container(event: step.event, parent: step.id))
                if let branch = step.content.secondaryBranch {
                    branchSection(Self.title(of: branch), FlowDesign.Container(event: step.event, parent: step.id, branch: branch))
                }
                Divider()
            }
            presentationRows(step.id)
            Divider()
            HStack {
                Button { store.editFlow { $0.move(step.id, by: -1) } } label: { Image(systemName: "arrow.up") }
                    .help("Move up").disabled(isFirst(step))
                Button { store.editFlow { $0.move(step.id, by: 1) } } label: { Image(systemName: "arrow.down") }
                    .help("Move down").disabled(isLast(step))
                Spacer()
                Button("Duplicate") { store.duplicateFlowItem(step.id) }
                    .fixedSize()
                Button(role: .destructive) { store.removeFlowItem(step.id) } label: { Image(systemName: "trash") }
                .help("Delete step")
            }
            .controlSize(.small)
        }
        .panel(store.studioPanelColor)
    }

    private func sourceStep(_ step: DomainUserFlow.Step) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionTitle(step.title, symbol: step.symbol)
            Text("This step is written in the code and cannot be edited here.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .panel(store.studioPanelColor)
    }

    private func actionEditor(_ step: FlowDesign.Node, action: FlowAction) -> some View {
        let screens = flow.screens
        return VStack(alignment: .leading, spacing: 9) {
            Picker("Action", selection: Binding(
                get: { action.kind }, set: { kind in store.editFlow { $0.setAction(step.id, kind.defaultAction) } }
            )) {
                ForEach(FlowAction.Kind.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            switch action {
            case .openPage(_, let style):
                targetPicker(screens, action.target) { target in store.editFlow { $0.setTarget(of: step.id, to: target) } }
                Picker("Shows it", selection: Binding(
                    get: { style }, set: { value in store.editFlow { $0.setAction(step.id, .openPage(target: action.target, style: value)) } }
                )) {
                    ForEach(FlowAction.PageStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            case .openSheet(_, let detent, let grabber, let swipe):
                targetPicker(screens, action.target) { target in store.editFlow { $0.setTarget(of: step.id, to: target) } }
                Picker("Height", selection: Binding(
                    get: { detent }, set: { value in store.editFlow { $0.setAction(step.id, .openSheet(target: action.target, detent: value, grabber: grabber, swipeToDismiss: swipe)) } }
                )) {
                    ForEach(FlowAction.Detent.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Toggle("Grabber", isOn: Binding(
                    get: { grabber }, set: { value in store.editFlow { $0.setAction(step.id, .openSheet(target: action.target, detent: detent, grabber: value, swipeToDismiss: swipe)) } }
                ))
                Toggle("Swipe to dismiss", isOn: Binding(
                    get: { swipe }, set: { value in store.editFlow { $0.setAction(step.id, .openSheet(target: action.target, detent: detent, grabber: grabber, swipeToDismiss: value)) } }
                ))
            case .popover(let target):
                targetPicker(screens, target) { target in store.editFlow { $0.setTarget(of: step.id, to: target) } }
            case .dismissPage, .dismissSheet:
                EmptyView()
            case .goToURL(let url):
                field("URL") {
                    TextField("https://", text: Binding(
                        get: { url }, set: { value in store.editFlow { $0.setAction(step.id, .goToURL(url: value)) } }
                    )).textFieldStyle(.roundedBorder)
                }
            case .showAlert(let title):
                field("Alert title") {
                    TextField("Title", text: Binding(
                        get: { title }, set: { value in store.editFlow { $0.setAction(step.id, .showAlert(title: value)) } }
                    )).textFieldStyle(.roundedBorder)
                }
            case .callFunction(let function):
                let catalog = store.flowFunctionCatalog()
                let resolution = function.map { catalog.resolve($0) }
                Button {
                    store.activeSheet = .flowFunctionPicker(step: step.id)
                } label: {
                    HStack {
                        Image(systemName: "fx")
                        Text(resolution?.choice?.title ?? function.map { _ in "Function not found" } ?? "Choose Function…")
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    }
                    .padding(6)
                    .background(Color.purple.opacity(0.10))
                    .cornerRadius(6)
                }
                .buttonStyle(.plain)
                let call = step.call ?? FlowCallSettings()
                ForEach(Array((function?.signature.inputs ?? []).enumerated()), id: \.offset) { index, parameter in
                    field(parameter) {
                        expressionField(call.argument(index)) { text in
                            var changed = call
                            changed.setArgument(index, text)
                            store.editFlow { $0.setCall(step.id, changed) }
                        }
                    }
                }
                field("Stores its result in") {
                    TextField("Variable", text: Binding(
                        get: { call.resultVariable ?? "" },
                        set: { text in store.editFlow { $0.setCall(step.id, FlowCallSettings(arguments: call.arguments, resultVariable: text.isEmpty ? nil : text, stub: call.stub)) } }
                    )).textFieldStyle(.roundedBorder)
                }
                field("Simulated return (ƒx)") {
                    TextField("e.g. arg1 == 10", text: Binding(
                        get: { call.stub ?? "" },
                        set: { text in store.editFlow { $0.setCall(step.id, FlowCallSettings(arguments: call.arguments, resultVariable: call.resultVariable, stub: text.isEmpty ? nil : text)) } }
                    )).textFieldStyle(.roundedBorder)
                }
            case .setVariable(let name, let expression):
                field("Variable") {
                    TextField("name", text: Binding(
                        get: { name }, set: { value in store.editFlow { $0.setAction(step.id, .setVariable(name: value, expression: expression)) } }
                    )).textFieldStyle(.roundedBorder)
                }
                field("Value") { expressionField(expression) { text in store.editFlow { $0.setAction(step.id, .setVariable(name: name, expression: text)) } } }
            }
        }
    }

    private func targetPicker(_ screens: [DomainUserFlow.Screen], _ target: String?, set: @escaping (String?) -> Void) -> some View {
        Picker("Target", selection: Binding(get: { target }, set: set)) {
            Text("None").tag(Optional<String>.none)
            ForEach(screens) { Text($0.name).tag(Optional($0.id)) }
        }
    }

    private func expressionField(_ value: String, set: @escaping (String) -> Void) -> some View {
        TextField("Expression", text: Binding(get: { value }, set: set))
            .font(.system(size: 12, design: .monospaced))
            .textFieldStyle(.roundedBorder)
    }

    // MARK: Project

    private var projectEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("Project", symbol: "gearshape")
            Button {
                store.activeSheet = .flowVariables
            } label: {
                Label("Variables…", systemImage: "variable")
            }
            .controlSize(.small)
            HStack {
                Text("Prefabs").font(.system(size: 12, weight: .semibold))
                Spacer()
                Button {
                    if let source = store.flowPrefabSource { store.activeSheet = .flowText(.savePrefab(source.id)) }
                } label: { Image(systemName: "plus") }
                    .help("Save the selected screen or trigger as a prefab")
                    .disabled(store.flowPrefabSource == nil)
            }
            if store.flowPrefabs.isEmpty {
                Text("No prefabs yet. Select a screen or a trigger and save it to reuse it in any map.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(store.flowPrefabs, id: \.name) { prefab in
                HStack(spacing: 6) {
                    Image(systemName: prefab.screenName == nil ? "bolt.fill" : "macwindow").foregroundStyle(.pink)
                    Text(prefab.name).lineLimit(1)
                    Spacer()
                    Button("Insert") { store.insertFlowPrefab(prefab) }
                        .controlSize(.small)
                        .disabled(prefab.screenName == nil && store.flowSelectedScreen == nil)
                    Button { store.activeSheet = .flowText(.renamePrefab(prefab.id)) } label: { Image(systemName: "pencil") }
                        .buttonStyle(.plain)
                        .help("Rename prefab")
                    Button(role: .destructive) { store.flowPrefabPendingDeletion = prefab.name } label: { Image(systemName: "xmark") }
                        .buttonStyle(.plain)
                        .help("Delete prefab")
                }
            }
        }
        .panel(store.studioPanelColor)
    }

    // MARK: Helpers

    /// A text field over a planned screen's name; written straight into the planned flow.
    private func screenName(_ id: String) -> Binding<String> {
        Binding(
            get: { design.screens.first { $0.id == id }?.name ?? "" },
            set: { value in store.editFlow { design in
                guard let index = design.screens.firstIndex(where: { $0.id == id }) else { return }
                design.screens[index].name = value
            } }
        )
    }

    /// A text field over a planned trigger's text; written straight into the planned flow.
    private func eventString(_ id: String, _ keyPath: WritableKeyPath<FlowDesign.Event, String>) -> Binding<String> {
        Binding(
            get: { design.events.first { $0.id == id }?[keyPath: keyPath] ?? "" },
            set: { value in store.editFlow { design in
                guard let index = design.events.firstIndex(where: { $0.id == id }) else { return }
                design.events[index][keyPath: keyPath] = value
            } }
        )
    }

    private func title(for step: FlowDesign.Node) -> String {
        switch step.content {
        case .action(let action): action.title(screenName: { id in flow.screens.first { $0.id == id }?.name })
        case .condition: "Condition"
        case .delay: "Delay"
        case .loop: "Loop"
        case .animate: "Animate"
        }
    }

    private func symbol(for step: FlowDesign.Node) -> String {
        switch step.content {
        case .action(let action): action.kind.symbol
        case .condition: "arrow.triangle.branch"
        case .delay: "timer"
        case .loop: "repeat"
        case .animate: "sparkles"
        }
    }

    private func flowStep(_ id: String) -> DomainUserFlow.Step? {
        flow.screens.flatMap(\.events).flatMap(\.steps).first { $0.id == id }
    }

    private func isFirst(_ step: FlowDesign.Node) -> Bool { design.siblings(of: step.id).first?.id == step.id }
    private func isLast(_ step: FlowDesign.Node) -> Bool { design.siblings(of: step.id).last?.id == step.id }

    private func sectionTitle(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol).font(.system(size: 12, weight: .semibold)).lineLimit(1)
    }

    private func field<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func hint(_ text: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol).font(.title2).foregroundStyle(.secondary)
            Text(text).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(store.studioPanelColor)
    }
}

private extension Double {
    /// A number as typed in a field: no trailing `.0`.
    var trimmed: String {
        Int(exactly: self).map { String($0) } ?? String(self)
    }
}

/// A field for a number of seconds. It keeps what is typed as it is typed: writing back the number read from it would
/// turn "0." into "0" before its decimals are in.
private struct SecondsField: View {
    let value: String
    let set: (String) -> Void
    @State private var draft: String

    init(value: String, set: @escaping (String) -> Void) {
        self.value = value
        self.set = set
        _draft = State(wrappedValue: value)
    }

    var body: some View {
        TextField("Seconds", text: Binding(get: { draft }, set: { text in
            guard text != draft else { return }
            draft = text
            set(text.trimmingCharacters(in: .whitespaces))
        }))
        .textFieldStyle(.roundedBorder)
        .onChange(of: value) {
            let typed = draft.trimmingCharacters(in: .whitespaces)
            if typed != value, Double(typed)?.trimmed != value { draft = value }
        }
    }
}

private struct LabeledContent<T: View>: View {
    let title: String
    @ViewBuilder let content: () -> T

    init(_ title: String, @ViewBuilder content: @escaping () -> T) {
        self.title = title
        self.content = content
    }

    var body: some View {
        HStack {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Spacer()
            content()
        }
    }
}

private extension View {
    func panel(_ color: Color) -> some View {
        self.padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color)
            .cornerRadius(8)
    }
}

/// A field for a comment. It keeps what is typed as it is typed, since a comment is kept without the spaces around it.
private struct CommentField: View {
    let value: String
    let set: (String) -> Void
    @State private var draft: String

    init(value: String, set: @escaping (String) -> Void) {
        self.value = value
        self.set = set
        _draft = State(wrappedValue: value)
    }

    var body: some View {
        TextField("Why this exists", text: Binding(get: { draft }, set: { text in
            guard text != draft else { return }
            draft = text
            set(text)
        }))
        .textFieldStyle(.roundedBorder)
        .onChange(of: value) {
            if draft.trimmingCharacters(in: .whitespacesAndNewlines) != value { draft = value }
        }
    }
}

/// What the triggers of a screen are for, in the order the inspector lists them.
private enum TriggerGroup: String, CaseIterable {
    case navigation = "Navigation", taps = "Taps", lifecycle = "Lifecycle", changes = "Changes"

    init(_ event: DomainUserFlow.Event) {
        switch event.kind {
        case _ where event.navigates: self = .navigation
        case "onAppear", "onDisappear", "task": self = .lifecycle
        case "onChange", "onReceive", "onOpenURL", "refreshable": self = .changes
        default: self = .taps
        }
    }
}
