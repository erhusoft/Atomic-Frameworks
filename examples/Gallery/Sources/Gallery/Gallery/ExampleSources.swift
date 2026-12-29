// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

/// Swift examples shown beneath their corresponding demo sections.
enum ExampleSources {
    static func code(for header: String) -> String? { all[header] }

    private static let all: [String: String] = [
        "Content shape interaction": """
        AnyView(Triangle().fill(.accent)
            .frame(width: 120, height: 90)
            .contentShape(Triangle()))
            .padding(12)
            .frame(width: 160, height: 120)
            .onTapGesture { triangleTaps += 1 }
            .onHover { triangleHovered = $0 }
            .contextMenu { Button("Reset triangle count") { triangleTaps = 0 } }
        // NestedContours contains two rectangles with the same winding.
        NestedContours().fill(.orange, style: FillStyle(eoFill: true))
            .frame(width: 120, height: 90)
            .onTapGesture { ringTaps += 1 }
            .contentShape(NestedContours(), eoFill: true)
        """,
        "Path containment": """
        let bounds = CGRect(origin: CGPoint(x: 0, y: 0),
            size: CGSize(width: 110, height: 90))
        var path = Path(bounds)
        path.addRect(CGRect(origin: CGPoint(x: 18, y: 18),
            size: CGSize(width: 74, height: 54)))
        let center = CGPoint(x: 55, y: 45)
        path.contains(center) // non-zero winding
        path.contains(center, eoFill: true) // even-odd
        Path(ellipseIn: bounds).contains(center)
        """,
        "Clipping to the view bounds": """
        Text("Long text extending past the bounds")
            .fixedSize()
            .frame(width: 180, height: 36, alignment: .leading)
            .clipped() // antialiased defaults to false.
        LinearGradient(colors: [.blue, .green], startPoint: .leading, endPoint: .trailing)
            .frame(width: 180, height: 72)
            .scaleEffect(1.4)
            .clipped(antialiased: true)
        """,
        "Fill rules and clipping holes": """
        struct NestedContours: Shape {
            func path(in rect: CGRect) -> Path {
                var path = Path(rect)
                if rect.size.width > 36 && rect.size.height > 36 {
                    path.addRect(CGRect(
                        origin: CGPoint(x: rect.origin.x + 18, y: rect.origin.y + 18),
                        size: CGSize(width: rect.size.width - 36, height: rect.size.height - 36)))
                }
                return path
            }
        }
        NestedContours().fill(.blue, style: FillStyle(eoFill: true))
            .frame(width: 110, height: 90)
        LinearGradient(colors: [.orange, .red], startPoint: .top, endPoint: .bottom)
            .frame(width: 110, height: 90)
            .clipShape(NestedContours(), style: FillStyle(eoFill: true))
        """,
        "Gradient strokes": """
        RoundedRectangle(cornerRadius: 24)
            .strokeBorder(LinearGradient(colors: [.blue, .purple, .red],
                startPoint: .leading, endPoint: .trailing), lineWidth: 10)
            .frame(width: 140, height: 90)
        UnevenRoundedRectangle(topLeadingRadius: 32, bottomTrailingRadius: 24)
            .strokeBorder(RadialGradient(colors: [.yellow, .orange, .red],
                center: .center, startRadius: 0, endRadius: 70),
                style: StrokeStyle(lineWidth: 6, lineCap: .round, dash: [10, 6]))
            .frame(width: 140, height: 90)
        Ellipse().strokeBorder(.ellipticalGradient(colors: [.white, .blue]), lineWidth: 10)
            .frame(width: 140, height: 90)
        """,
        "Stroke styles": """
        RoundedRectangle(cornerRadius: 20)
            .strokeBorder(.blue, style: StrokeStyle(
                lineWidth: 4, lineCap: .round, dash: [8, 6]))
            .frame(width: 130, height: 80)
        UnevenRoundedRectangle(topLeadingRadius: 28, bottomTrailingRadius: 20)
            .strokeBorder(.orange, style: StrokeStyle(
                lineWidth: 4, dash: [12, 4, 2], dashPhase: 5))
            .frame(width: 130, height: 80)
        // Canvas also supports context.stroke(path, with: .color(.blue), style: ...).
        """,
        "Inset shapes and inner borders": """
        RoundedRectangle(cornerRadius: 24)
            .strokeBorder(.orange, lineWidth: 10)
            .frame(width: 100, height: 72)
        UnevenRoundedRectangle(
            topLeadingRadius: 32, bottomTrailingRadius: 24, style: .circular)
            .strokeBorder(.blue, lineWidth: 10)
            .frame(width: 130, height: 80)
        UnevenRoundedRectangle(topLeadingRadius: 32, bottomTrailingRadius: 24)
            .inset(by: 6).inset(by: 4)
            .fill(.orange).frame(width: 130, height: 80)
        """,
        "Clipping with custom shapes": """
        LinearGradient(colors: [.blue, .green], startPoint: .topLeading, endPoint: .bottomTrailing)
            .frame(width: 160, height: 96)
            .clipShape(UnevenRoundedRectangle(
                topLeadingRadius: 40, bottomTrailingRadius: 40))

        Rectangle().fill(.green).frame(width: 120, height: 96)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32))
            .clipShape(Triangle()) // Nested custom clips intersect.
        """,
        "Uneven rounded corners": """
        UnevenRoundedRectangle(
            topLeadingRadius: 28,
            bottomTrailingRadius: 28,
            style: .circular
        )
        .fill(.accent)
        .frame(width: 120, height: 72)

        Text("Independent corner radii").padding(16)
            .background(.cardSecondary, in: UnevenRoundedRectangle(
                topLeadingRadius: 20, bottomTrailingRadius: 20))
        // continuous currently uses a framework approximation.
        """,
        "Monospaced digits": """
        Text("111,111.00").monospacedDigit()
        Text("888,888.00").font(.system(size: 24).monospacedDigit())
        VStack {
            Text("111,111.00")
            Text("888,888.00")
            TextField("Amount", text: $amount)
        }
        .monospacedDigit()
        """,
        "Table column header visibility": """
        @State private var showsHeaders = false

        Table(people.sorted(using: sortOrder), selection: $selectedPerson, sortOrder: $sortOrder) {
            TableColumn("Name", value: \\.name)
            TableColumn("City", value: \\.city)
        }
        .tableStyle(.inset)
        .tableColumnHeaders(showsHeaders ? .visible : .hidden)

        // A local automatic value restores the default behavior.
        Table(people) { TableColumn("Name", value: \\.name) }
            .tableColumnHeaders(.automatic)
        """,
        "Minimum list header height": """
        HStack {
            List {
                Section("At least 44 points") { Text("First row") }
                Section { Text("Content can exceed the minimum") } header: {
                    VStack {
                        Text("A taller header")
                        Text("Second line")
                        Text("Third line")
                    }
                }
            }
            .environment(\\.defaultMinListHeaderHeight, 44)
            List {
                Section("Automatic height") { Text("First row") }
                Section { Text("No header, no reserved space") }
            }
            .environment(\\.defaultMinListHeaderHeight, nil)
        }
        .environment(\\.defaultMinListHeaderHeight, 64)
        """,
        "Minimum list row height": """
        List {
            Text("At least 48 points")
            Text("Insets remain part of the row").listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            VStack(alignment: .leading, spacing: 8) {
                Text("A taller row")
                Text("Content can exceed the minimum")
                Text("The row grows to fit")
            }
        }
        .environment(\\.defaultMinListRowHeight, 48)
        """,
        "List row separator edges": """
        List {
            Text("Top blue")
                .listRowSeparator(.visible, edges: .top)
                .listRowSeparatorTint(.blue, edges: .top)
            Text("Bottom green")
                .listRowSeparator(.visible, edges: .bottom)
                .listRowSeparatorTint(.green, edges: .bottom)
            Text("Only bottom remains")
                .listRowSeparator(.visible)
                .listRowSeparator(.hidden, edges: .top)
        }
        """,
        "Generated list sections": """
        List {
            ForEach(0..<20, id: \\.self) { section in
                Section("Group \\(section + 1)") {
                    ForEach(0..<4, id: \\.self) { row in Text("Row \\(row + 1)") }
                }
                .headerProminence(.increased)
                .listSectionSeparator(.visible, edges: .bottom)
            }
        }
        .alternatingRowBackgrounds()
        """,
        "Sidebar item tints": """
        List {
            Label("Favorites", systemImage: "star").listItemTint(.red)
            Label("Places", systemImage: "mappin.and.ellipse").listItemTint(.fixed(.green))
            Section("Monochrome") {
                Label("People", systemImage: "person")
                Label("Inherited tint", systemImage: "folder").listItemTint(nil as Color?)
            }
            .listItemTint(.monochrome)
        }
        .listStyle(.sidebar)
        .listItemTint(.preferred(.blue))
        """,
        "Inset table style": """
        Table(people, selection: $selectedPerson) {
            TableColumn("Name", value: \\.name)
            TableColumn("City", value: \\.city)
        }
        .tableStyle(.inset)
        """,
        "Bordered table without stripes": """
        Table(people) { TableColumn("Name", value: \\.name) }
            .tableStyle(.bordered)
            .alternatingRowBackgrounds(.disabled)
        """,
        "Alternating list rows": """
        List(selection: $selectedPerson) {
            ForEach(people) { person in Text(person.name) }
        }
        .alternatingRowBackgrounds()
        """,
        "Button border shapes": """
        Button("Save") { save() }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
        Button("+") { add() }.frame(width: 36, height: 36)
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
        """,
        "PrimitiveButtonStyle": """
        struct DoubleClickButtonStyle: PrimitiveButtonStyle {
            func makeBody(configuration: Configuration) -> some View {
                configuration.label.padding(8).border(.accent)
                    .onTapGesture(count: 2) { configuration.trigger() }
            }
        }
        Button("Double-click") { save() }.buttonStyle(DoubleClickButtonStyle())
        // Button(configuration) keeps the standard activation.
        """,
        "Menu ordering": """
        Menu("Options") {
            Button("First") { first() }
            Button("Second") { second() }
            Divider()
            Button("Last") { last() }
        }
        .menuOrder(.fixed)
        // .fixed keeps the order from top to bottom, also when the menu opens above its control.
        """,
        "Borderless menu indicator": """
        Menu("Options") { Button("Choose") { choose() } }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
        """,
        "Menu indicator visibility": """
        HStack {
            Menu("Hidden") { Button("Choose") { choose() } }
            Menu("Visible") { Button("Choose") { choose() } }
                .menuIndicator(.visible)
        }
        .menuIndicator(.hidden)
        // A style of your own can read @Environment(\\.menuIndicatorVisibility).
        """,
        "Gauge with hidden labels": """
        Gauge(value: speed, in: 0...200) { Text("Speed") } currentValueLabel: {
            Text("\\(Int(speed)) km/h")
        } minimumValueLabel: { Text("0") } maximumValueLabel: { Text("200") }
        .gaugeStyle(.linearCapacity)
        .labelsHidden()
        // The current value and the ends stay visible.
        """,
        "labelsHidden: external labels only": """
        HStack {
            Toggle("Done", isOn: $done)
            Toggle("Notifications", isOn: $done).toggleStyle(.switch)
            Stepper("Count", value: $count, in: 0...100)
            Button("Save") { save() }
        }
        .labelsHidden()
        """,
        "ControlGroupStyle": """
        struct TitledControlGroupStyle: ControlGroupStyle {
            func makeBody(configuration: Configuration) -> some View {
                VStack(alignment: .leading, spacing: 6) {
                    configuration.label.font(.caption).foregroundColor(.secondary)
                    ControlGroup(configuration)
                }
            }
        }
        ControlGroup("Related actions") {
            Button("Add") { count += 1 }
            Button("Remove") { count = max(0, count - 1) }
        }
        .controlGroupStyle(TitledControlGroupStyle())
        """,
        "Gauge styles": """
        Gauge(value: speed, in: 0...200) { Text("Speed") } currentValueLabel: {
            Text("\\(Int(speed)) km/h")
        } minimumValueLabel: { Text("0") } maximumValueLabel: { Text("200") }
        .gaugeStyle(.linearCapacity)

        struct SegmentedGaugeStyle: GaugeStyle {
            func makeBody(configuration: Configuration) -> some View {
                VStack(alignment: .leading, spacing: 8) {
                    configuration.label
                    HStack(spacing: 4) {
                        ForEach(0..<10, id: \\.self) { index in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Double(index) / 10 < configuration.value ? Color.accent : Color.cardStroke)
                                .frame(width: 18, height: 20)
                        }
                    }
                    if let current = configuration.currentValueLabel { current }
                }
            }
        }
        Gauge(value: speed, in: 0...200) { Text("Speed") }
            .gaugeStyle(SegmentedGaugeStyle())
        """,
        "A custom DisclosureGroup style": """
        struct CardDisclosureGroupStyle: DisclosureGroupStyle {
            func makeBody(configuration: Configuration) -> some View {
                VStack(alignment: .leading, spacing: 10) {
                    Button(action: { configuration.isExpanded.toggle() }) {
                        HStack {
                            configuration.label
                            Spacer()
                            Text(configuration.isExpanded ? "Hide" : "Show").foregroundColor(.accent)
                        }
                    }.buttonStyle(.plain)
                    if configuration.isExpanded { configuration.content }
                }
                .padding(12).background(.cardSecondary).border(.cardStroke).cornerRadius(8)
            }
        }
        DisclosureGroup {
            Toggle("Use cache", isOn: $useCache)
        } label: {
            Label("Connection options", systemImage: "info.circle")
        }
        .disclosureGroupStyle(CardDisclosureGroupStyle())
        """,
        "A standard button": """
        Button("Continue (\\(activations))") { activations += 1 }
            .disabled(disableStandard)
        """,
        "Button styles": """
        Button("Automatic") { record("Automatic") }.disabled(disableStandard)
        Button("Bordered") { record("Bordered") }.buttonStyle(.bordered)
        Button("Borderless") { record("Borderless") }.buttonStyle(.borderless)
        Button("Plain") { record("Plain") }.buttonStyle(.plain)
        Button("Prominent") { record("Prominent") }.buttonStyle(.borderedProminent)
        """,
        "Color variants with tint": """
        Button("Success") { record("Success") }
            .buttonStyle(.borderedProminent)
            .tint(.green)
        """,
        "Disabled buttons": """
        Button("Disabled standard") {}.disabled(true)
        Button("Disabled prominent") {}.buttonStyle(.borderedProminent).disabled(true)
        """,
        "A Menu with commands, a divider and a destructive one": """
        Menu("Email") {
            Button("Send") { send() }
            Button("Reply") { reply() }
            Divider()
            Button("Delete", role: .destructive) { delete() }
        }
        """,
        "Menu styles": """
        Menu("Button") { Button("Choose") { choose() } }
            .menuStyle(.button).buttonStyle(.bordered)
        Menu("Borderless") { Button("Choose") { choose() } }
            .menuStyle(.button).buttonStyle(.borderless)

        struct OutlinedMenuStyle: MenuStyle {
            func makeBody(configuration: Configuration) -> some View {
                Menu(configuration).menuStyle(.button)
                    .padding(6).border(.accent).cornerRadius(8)
            }
        }
        Menu("Custom") { Button("Choose") { choose() } }
            .menuStyle(OutlinedMenuStyle())
        """,
        "A Menu with a primary action": """
        Menu("Save") {
            Button("Save as…") { saveAs() }
            Button("Save a copy") { saveCopy() }
        } primaryAction: { save() }
        """,
        "A popover with any content": """
        Button("Empty cart") { isOpen = true }
            .popover(isPresented: $isOpen) {
                Text("All items will be removed. Do you want to continue?")
                Button("Cancel") { isOpen = false }
                Button("Yes, empty my cart") {
                    itemCount = 0
                    isOpen = false
                }
            }
        """,
        "An alert with three buttons": """
        content
            .alert("Save your work?", isPresented: $showsAlert) {
                Button("Save") { save() }
                Button("Don't save") { discard() }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("If you don't save, your changes will be lost.")
            }
        """,
        "A confirmationDialog with a destructive action": """
        Button("Delete the file") { asksToConfirm = true }
            .confirmationDialog("Delete this file?", isPresented: $asksToConfirm) {
                Button("Delete", role: .destructive) { delete() }
                Button("Keep") { }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("It cannot be recovered.")
            }
        """,
        "A sheet with its own content": """
        Button("Rename…") { showsSheet = true }
            .sheet(isPresented: $showsSheet) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Rename").font(.title)
                    TextField("Name", text: $name)
                    Button("Done") { showsSheet = false }
                }
            }
        """,
        "A toolbar with items at the left, the middle and the right": """
        content
            .toolbar {
                ToolbarItem(placement: .navigation) { Button("Reset") { reset() } }
                ToolbarItem(placement: .principal) { Text("Inbox") }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Add") { add() }
                    Button("Add two") { addTwo() }
                }
            }
        """,
        "A date picker with fields": """
        DatePicker("Birthday", selection: $date, displayedComponents: .date)
            .datePickerStyle(.field)
        """,
        "A graphical date picker": """
        DatePicker("Calendar", selection: $date, displayedComponents: .date)
            .datePickerStyle(.graphical)
        """,
        "A time picker": """
        DatePicker("Alarm", selection: $alarm, displayedComponents: .hourAndMinute)
        """,
        "A Toggle (a checkbox, as on macOS)": """
        Toggle("I agree to the terms", isOn: $agree)
        """,
        "A Toggle with the switch style": """
        Toggle("Wi-Fi", isOn: $wifi).toggleStyle(.switch)
        """,
        "A Toggle with the button style": """
        Toggle("Bold", isOn: $bold).toggleStyle(.button)
        Toggle("Italic", isOn: $italic).toggleStyle(.button)
        """,
        "A Toggle for several: it shows a dash when only some are on": """
        Toggle("Select all", sources: $options, isOn: \\.isSelected)
        """,
        "A Picker (a menu, the default)": """
        Picker("Colors", selection: $color) {
            Text("Blue").tag("Blue")
            Text("Green").tag("Green")
            Text("Red").tag("Red")
        }
        """,
        "A Picker with the radio group style": """
        Picker("Options", selection: $option) {
            ForEach(["Option 1", "Option 2", "Option 3"], id: \\.self) { Text($0) }
        }
        .pickerStyle(.radioGroup)
        """,
        "A Picker with the segmented style": """
        Picker("Alignment", selection: $alignment) {
            Text("Left").tag("Left")
            Text("Center").tag("Center")
            Text("Right").tag("Right")
        }
        .pickerStyle(.segmented)
        """,
        "A Picker over numbers": """
        Picker("Size", selection: $size) {
            Text("Small").tag(1)
            Text("Medium").tag(2)
            Text("Large").tag(3)
        }
        """,
        "A Stepper over a whole number with bounds": """
        Stepper("Quantity", value: $quantity, in: 0...10)
        """,
        "A Stepper over a decimal number, in steps of 0.1": """
        Stepper("Volume", value: $volume, in: 0...1, step: 0.1)
        """,
        "A Stepper that runs your own closures": """
        Stepper("Page", onIncrement: { page += 1 }, onDecrement: { page -= 1 })
        """,
        "A ProgressView with a value is a bar": """
        ProgressView("Downloading", value: download)
        """,
        "A ProgressView with a total": """
        ProgressView(value: 32, total: 50)
        """,
        "A ProgressView without a value is a spinner": """
        ProgressView()
        ProgressView("Loading")
        """,
        "An indeterminate bar": """
        ProgressView().progressViewStyle(.linear)
        """,
        "Drag a card to the other column (Escape cancels)": """
        column("To do", items: todo, highlighted: overTodo)
            .dropDestination(for: String.self, action: { cards, _ in
                move(cards, toDone: false)
                return true
            }, isTargeted: { overTodo = $0 })

        // and each card in a column:
        Text(item).draggable(item)
        """,
        "Ellipse, Circle and Capsule": """
        Ellipse().fill(.orange).frame(width: 110, height: 56)
        Circle().fill(.accent).frame(width: 56, height: 56)
        """,
        "A shape of your own, from a Path": """
        struct Triangle: Shape {
            func path(in rect: CGRect) -> Path {
                Path { path in
                    path.move(to: CGPoint(x: rect.size.width / 2, y: 0))
                    path.addLine(to: CGPoint(x: rect.size.width, y: rect.size.height))
                    path.addLine(to: CGPoint(x: 0, y: rect.size.height))
                    path.closeSubpath()
                }
            }
        }

        Triangle().fill(.red).frame(width: 64, height: 56)
        """,
        "A Canvas draws by hand": """
        Canvas { context, size in
            var wave = Path()
            wave.move(to: CGPoint(x: 0, y: size.height / 2))
            for x in stride(from: 0.0, through: size.width, by: 3) {
                wave.addLine(to: CGPoint(x: x, y: size.height / 2 + sin(x / 14) * 20))
            }
            context.stroke(wave, with: .color(.accent), lineWidth: 2)
        }
        .frame(height: 90)
        """,
        "An OutlineGroup shows a tree you can expand": """
        OutlineGroup(files, children: \\.children) { item in
            Label(item.name, systemImage: item.children == nil ? "doc.text" : "folder")
        }
        """,
        "GeometryReader gives its content the size it was offered": """
        GeometryReader { proxy in
            Rectangle().fill(.accent)
                .frame(width: proxy.size.width * 0.6, height: 14)
        }
        .frame(height: 90)
        """,
        "ScrollViewReader scrolls to a view marked with id": """
        ScrollViewReader { proxy in
            Button("Row 25") { proxy.scrollTo(25, anchor: .top) }
            ScrollView {
                ForEach(1..<51, id: \\.self) { row in
                    Text("Row \\(row)").id(row)
                }
            }
            .frame(height: 150)
        }
        """,
        "A contextMenu opens with a secondary click": """
        Text("Secondary-click me")
            .contextMenu {
                Button("Copy") { copy() }
                Divider()
                Button("Delete", role: .destructive) { delete() }
            }
        """,
        "Each row of a list can have its own menu": """
        ForEach(notes, id: \\.self) { note in
            Text(note).contextMenu {
                Button("Delete", role: .destructive) { notes.removeAll { $0 == note } }
            }
        }
        """,
        "help shows a tip after the pointer rests on a control": """
        Button("Save") {}
            .help("Save the document")
        """,
        "A tip can go on a field, a toggle or a whole group": """
        TextField("Name", text: $name)
            .help("Your name, as it appears on the invoice")
        """,
        "A tip set on something inside wins over the group's": """
        HStack {
            Button("Cut") {}.help("Cut the selection")
            Button("Copy") {}
        }
        .help("Edit commands")
        """,
        "A Link opens a web page with the system's browser": """
        Link("The Swift language", destination: URL(string: "https://www.swift.org")!)
        """,
        "A Link can open an email address": """
        Link(destination: URL(string: "mailto:hello@example.com")!) {
            Label("Write to us", systemImage: "info.circle")
        }
        """,
        "openURL lets the app handle links itself": """
        Link("Handled by the app", destination: url)
            .environment(\\.openURL, OpenURLAction { url in
                lastLink = url.absoluteString
                return .handled
            })
        """,
        "A Form with sections": """
        Form {
            Section("General") {
                Toggle("Open at login", isOn: $launchAtLogin)
                LabeledContent("Version", value: "1.4")
            }
            Section("Appearance") {
                Picker("Theme", selection: $theme) {
                    Text("Light").tag(0)
                    Text("Dark").tag(1)
                }
            }
        }
        """,
        "A grouped Form": """
        Form {
            Section("Account") {
                TextField("Name", text: $name)
                Toggle("Notifications", isOn: $notifications)
            }
            Section("About") {
                LabeledContent("Build", value: "2026.11")
            }
        }
        .formStyle(.grouped)
        """,
        "A custom labeled content style": """
        struct StackedLabeledContentStyle: LabeledContentStyle {
            func makeBody(configuration: Configuration) -> some View {
                VStack(alignment: .leading, spacing: 6) {
                    configuration.label.font(.caption).foregroundColor(.secondary)
                    configuration.content
                }
            }
        }
        VStack(alignment: .leading, spacing: 12) {
            LabeledContent("Display name") { TextField("", text: $name) }
            LabeledContent("Version", value: "1.4")
        }
        .labeledContentStyle(StackedLabeledContentStyle())
        """,
        "A custom GroupBox style": """
        struct AccentGroupBoxStyle: GroupBoxStyle {
            func makeBody(configuration: Configuration) -> some View {
                VStack(alignment: .leading, spacing: 8) {
                    configuration.label.foregroundColor(.accent).bold()
                    configuration.content
                }
                .padding(12)
                .background(Color.accent.opacity(0.08))
                .border(.accent)
                .cornerRadius(8)
            }
        }
        GroupBox("Connectivity") {
            Toggle("Wi-Fi", isOn: $wifi)
            Toggle("Bluetooth", isOn: $bluetooth)
        }
        .groupBoxStyle(AccentGroupBoxStyle())
        """,
        "A GroupBox with a title": """
        GroupBox("Network") {
            Toggle("Wi-Fi", isOn: $wifi)
            Toggle("Bluetooth", isOn: $bluetooth)
        }
        """,
        "A GroupBox without a label": """
        GroupBox {
            Text("Related content sits in a soft panel.")
        }
        """,
        "A GroupBox whose label is a view": """
        GroupBox {
            Text("The label can be any view.")
        } label: {
            Label("Settings", systemImage: "info.circle")
        }
        """,
        "A Gauge shows a value in a range": """
        Gauge(value: 0.62) { Text("Battery") }
        """,
        "A Gauge with value labels": """
        Gauge(value: speed, in: 0...200) {
            Text("Speed")
        } currentValueLabel: {
            Text("\\(Int(speed)) km/h")
        } minimumValueLabel: {
            Text("0")
        } maximumValueLabel: {
            Text("200")
        }
        """,
        "ViewThatFits shows the first child that fits (resize the window)": """
        ViewThatFits {
            HStack(spacing: 8) {
                Text("Last synced 3 minutes ago, with 12 changes pending")
                Button("Refresh") {}
            }
            HStack(spacing: 8) {
                Text("Synced 3 min ago")
                Button("Refresh") {}
            }
            Button("Refresh") {}
        }
        """,
        "A TextEditor": """
        TextEditor(text: $notes)
        """,
        "A DisclosureGroup that pushes the content below it": """
        DisclosureGroup("Advanced settings", isExpanded: $isExpanded) {
            Toggle("Use cache", isOn: $useCache)
            Toggle("Show details", isOn: $showDetails)
        }
        """,
        "A DisclosureGroup that keeps its own state": """
        DisclosureGroup("More about this") { Text("Hidden until you open it.") }
        """,
        "A TextField with a label above it": """
        Text("Enter your name:")
        TextField("Name", text: $name)
        """,
        "A TextField limited to 10 characters with onChange": """
        TextField("Up to ten", text: $limited)
            .onChange(of: limited) { _, new in
                if new.count > 10 { limited = String(new.prefix(10)) }
            }
        """,
        "A SecureField": """
        SecureField("Enter a password", text: $password)
        """,
        "Example apps": """
        @Environment(\\.openWindow) private var openWindow

        Button("Settings") { openWindow(id: "example-settings") }
        Button("Swift Studio") { openWindow(id: "example-studio") }
        """,
        "Toolbar styles": """
        @Environment(\\.openWindow) private var openWindow

        Button("Unified") { openWindow(id: "demo-unified") }
        Button("Unified compact") { openWindow(id: "demo-compact") }
        Button("Expanded") { openWindow(id: "demo-expanded") }
        """,
        "A simple TextField": """
        TextField("Type something", text: $simpleText)
        """,
        "Submit with Enter": """
        TextField("Type a command and press Enter", text: $commandText)
            .onSubmit { lastSubmitted = commandText }
        """,
        "A disabled TextField": """
        TextField("Toggle the option on the right", text: $disabledText)
            .disabled(disableField)
        """,
        "Typography styles": """
        Text("Large title").font(.largeTitle)
        Text("Title").font(.title)
        Text("Section heading").font(.headline)
        Text("Body text").font(.body)
        Text("Caption").font(.caption).foregroundColor(.secondary)
        Text("Monospaced text").font(.system(.body, design: .monospaced))
        Text("Bold body text").bold()
        """,
        "Wrapping and inherited style": """
        Text("A long label that ends after two lines when its width is constrained.")
            .lineLimit(2)
            .frame(width: 320, alignment: .leading)
        Text("This paragraph has extra vertical space between each wrapped line.")
            .lineSpacing(6)
            .frame(width: 320, alignment: .leading)
        """,
        "A List with a selected row": """
        List(selection: $selectedRow) {
            ForEach(1...12, id: \\.self) { row in Text("Row \\(row)") }
        }
        """,
        "List style: plain": """
        List(selection: $selectedRow) {
            ForEach(1...12, id: \\.self) { row in Text("Row \\(row)") }
        }
        .listStyle(.plain)
        """,
        "List style: inset": """
        List(selection: $selectedRow) {
            ForEach(1...12, id: \\.self) { row in Text("Row \\(row)") }
        }
        .listStyle(.inset)
        """,
        "A List: scroll with the wheel, Tab to a row, then use the arrows": """
        List {
            ForEach(1...24, id: \\.self) { row in
                HStack(spacing: 12) {
                    Text("Row \\(row)")
                    Button("Like") { }
                }
            }
        }
        .frame(height: 220)
        """,
        "List: virtualize 10,000 indexed rows": """
        List {
            ForEach(1...10_000, id: \\.self) { row in
                Text("Record \\(row)")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(height: 220)
        """,
        "Hierarchical List: expand rows in a long tree": """
        List(items, children: \\.children) { item in
            Text(item.title)
        }
        .frame(height: 220)
        """,
        "A second, independent ScrollView": """
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(1...12, id: \\.self) { Text("Scrollable content item \\($0)") }
            }
        }
        .frame(height: 140)
        """,
        "LazyVStack: create rows as they approach the viewport": """
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 6) {
                ForEach(0..<100, id: \\.self) { item in
                    Text("Vertical item \\(item + 1)")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(height: 220)
        """,
        "LazyHStack: scroll through 100 items": """
        ScrollView(.horizontal) {
            LazyHStack(spacing: 8) {
                ForEach(0..<100, id: \\.self) { item in
                    Text("Cell \\(item)")
                        .frame(width: 112, height: 58)
                        .background(.card)
                        .cornerRadius(8)
                }
            }
        }
        .frame(height: 100)
        """,
        "LazyVGrid: scroll through 120 cells": """
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 112))], spacing: 8) {
                ForEach(0..<120, id: \\.self) { item in
                    Text("Cell \\(item)")
                        .frame(width: 112, height: 58)
                        .background(.card)
                        .cornerRadius(8)
                }
            }
        }
        .frame(height: 220)
        """,
        "LazyHGrid: scroll through 120 cells": """
        ScrollView(.horizontal) {
            LazyHGrid(rows: [GridItem(.fixed(58)), GridItem(.fixed(58)), GridItem(.fixed(58))], spacing: 8) {
                ForEach(0..<120, id: \\.self) { item in
                    Text("Cell \\(item)")
                        .frame(width: 112, height: 58)
                        .background(.card)
                        .cornerRadius(8)
                }
            }
        }
        .frame(height: 220)
        """,
        "withTransaction animates the changes made inside it": """
        Button("Toggle") {
            withTransaction(\\.animation, .easeInOut(duration: 0.6)) { transacted.toggle() }
        }
        RoundedRectangle(cornerRadius: 6).fill(Color.mint)
            .frame(width: transacted ? 260 : 80, height: 28)
        """,
        "transaction(_:) changes animations within a subtree": """
        Button("Change both") { transactionScoped.toggle() }
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 6).fill(Color.blue)
                .frame(width: transactionScoped ? 180 : 72, height: 28)
            RoundedRectangle(cornerRadius: 6).fill(Color.orange)
                .frame(width: transactionScoped ? 180 : 72, height: 28)
        }
        .transaction { $0.animation = .easeInOut(duration: 0.5) }
        """,
        "PhaseAnimator goes through its phases on its own": """
        PhaseAnimator([false, true]) { grown in
            Circle().fill(Color.pink)
                .frame(width: grown ? 56 : 28, height: grown ? 56 : 28)
        } animation: { _ in .easeInOut(duration: 0.7) }
        """,
        "KeyframeAnimator plays its keyframes when the trigger changes": """
        struct Pulse { var scale = 1.0; var offset = 0.0 }

        Button("Pulse") { pulses += 1 }
        KeyframeAnimator(initialValue: Pulse(), trigger: pulses) { value in
            Circle().fill(Color.blue).frame(width: 36, height: 36)
                .scaleEffect(value.scale)
                .padding(.leading, value.offset)
        } keyframes: { _ in
            KeyframeTrack(\\Pulse.scale) {
                LinearKeyframe(1.6, duration: 0.18)
                SpringKeyframe(1.0, duration: 0.5, spring: .bouncy)
            }
            KeyframeTrack(\\Pulse.offset) {
                CubicKeyframe(80.0, duration: 0.4)
                CubicKeyframe(0.0, duration: 0.4)
            }
        }
        """,
        "contentTransition rolls a number when it changes": """
        Button("Add") { withAnimation(.easeOut(duration: 0.3)) { count += 1 } }
        Text("\\(count)").font(.title).contentTransition(.numericText())
        """,
        "matchedGeometryEffect makes two views one view that moves": """
        @Namespace private var hero

        if detailShown {
            RoundedRectangle(cornerRadius: 14).fill(Color.orange).frame(width: 240, height: 100)
                .matchedGeometryEffect(id: "card", in: hero)
        } else {
            RoundedRectangle(cornerRadius: 8).fill(Color.orange).frame(width: 70, height: 40)
                .matchedGeometryEffect(id: "card", in: hero)
        }
        Button("Grow") { withAnimation { detailShown.toggle() } }
        """,
        "withAnimation: size, color and corners change together": """
        Button("Toggle") {
            withAnimation(.easeInOut(duration: 0.5)) { expanded.toggle() }
        }
        RoundedRectangle(cornerRadius: expanded ? 28 : 8)
            .fill(expanded ? .green : .blue)
            .frame(width: expanded ? 280 : 120, height: expanded ? 110 : 56)
        """,
        "A spring moves a circle and overshoots a little": """
        Button("Move") { withAnimation(.spring()) { moved.toggle() } }
        Circle().fill(.orange).frame(width: 36, height: 36)
            .padding(.leading, moved ? 260 : 0)
        """,
        "animation(_:value:) animates the change of one value": """
        Stepper("Level", value: $level, in: 1...5)
        RoundedRectangle(cornerRadius: 6)
            .fill(.purple)
            .frame(width: Double(level) * 56, height: 24)
            .animation(.easeOut(duration: 0.3), value: level)
        """,
        "animation(_:value:) is scoped to its view subtree": """
        Button("Change both") {
            scopedExpanded.toggle()
            unscopedExpanded.toggle()
        }
        RoundedRectangle(cornerRadius: 8)
            .fill(.blue)
            .frame(width: scopedExpanded ? 180 : 72, height: 36)
            .animation(.easeInOut(duration: 0.5), value: scopedExpanded)
        RoundedRectangle(cornerRadius: 8)
            .fill(.orange)
            .frame(width: unscopedExpanded ? 180 : 72, height: 36)
        """,
        "List row insets": """
        List {
            Text("Leading 28")
                .listRowInsets(EdgeInsets(top: 0, leading: 28, bottom: 0, trailing: 0))
            Text("nil keeps the default insets").listRowInsets(nil)
            Text("All edges 12")
                .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
        }
        """,
        "List section separators": """
        List {
            Section("Team") {
                ForEach(people) { person in Text(person.name) }
            }
            .headerProminence(.increased)
            .listSectionSeparator(.visible)
            .listSectionSeparatorTint(.blue, edges: .top)
            Section("Other") { Text("Unassigned") }
        }
        """,
        "An Image that fits whole in its box": """
        Image("Landscape")
            .resizable().scaledToFit()
            .frame(width: 320, height: 160)
        """,
        "Four ways to fill a 120 by 80 box": """
        Image("Landscape").frame(width: 120, height: 80).clipped()
        Image("Landscape").resizable().frame(width: 120, height: 80)
        Image("Landscape").resizable().scaledToFit().frame(width: 120, height: 80)
        Image("Landscape").resizable().scaledToFill().frame(width: 120, height: 80).clipped()
        """,
        "Bars stack by series": """
        Chart(sales) { sale in
            BarMark(x: .value("Month", sale.month), y: .value("Units", sale.units))
                .foregroundStyle(by: .value("Region", sale.region))
        }
        .frame(height: 200)
        """,
        "onReceive listens to a publisher while the view is on screen": """
        @State private var timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

        Text("Seconds: \\(seconds)")
            .onReceive(timer) { _ in seconds += 1 }
        """,
    ]
}
