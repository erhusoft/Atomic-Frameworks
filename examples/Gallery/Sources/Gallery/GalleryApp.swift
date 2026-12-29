// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

// The gallery of components of SwiftArkUI, for macOS: the same source with SwiftUI and with AtomicUI (see run.py).
import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// The delegate that `@NSApplicationDelegateAdaptor` installs: it takes part in nothing for now.
#if os(Windows)
final class GalleryDelegate: _AppKitDelegate {
    init() {}
}
#elseif USE_ATOMIC_UI
final class GalleryDelegate: NSObject {}
#else
@MainActor final class GalleryDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {}
}
#endif

@main
struct GalleryApp: App {
    let navigation: GalleryNavigation
    let selection: GallerySelection
    let dialog = GalleryDialog()
    @NSApplicationDelegateAdaptor(GalleryDelegate.self) private var galleryDelegate

    init() {
        let selection = GallerySelection()
        self.selection = selection
        navigation = GalleryNavigation(selection: selection)
    }

    var body: some Scene {
        WindowGroup(GalleryCatalog.title()) {
            // `GALLERY_BENCHMARK=list` shows only the 10,000-row list, for repeatable scroll profiling.
            if ProcessInfo.processInfo.environment["GALLERY_BENCHMARK"] == "list" {
                ListPerformanceBenchmarkView()
            } else {
                ContentView()
                    .environmentObject(navigation)
                    .environmentObject(selection)
                    .environmentObject(dialog)
                    .environmentObject(CommandsProbe.shared)
                    // A link goes to the window that is open: without this, SwiftUI opens another one for each link.
                    .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
                    // `open gallery-native://page/Form` (or `gallery-atomic:`) opens that page of the gallery.
                    .onOpenURL { url in
                        guard url.host == "page" else { return }
                        let name = url.lastPathComponent
                        if GalleryCatalog.components.contains(where: { $0.name == name }) { selection.selected = name }
                    }
            }
        }
        .defaultSize(width: 1200, height: 800)
        .defaultPosition(.center)
        .commands {
            CommandMenu("Commands") {
                Button("Count") { CommandsProbe.shared.hit("⌘G") }
                    .keyboardShortcut("g", modifiers: .command)
                Button("Reset") { CommandsProbe.shared.reset() }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
                Menu("More") {
                    Button("Submenu action") { CommandsProbe.shared.hit("⌘T") }
                        .keyboardShortcut("t", modifiers: .command)
                }
            }
        }

        // Text documents: a window per file, with the File menu (New, Open, Save, Save As).
        DocumentGroup(newDocument: NoteFile(text: "")) { file in NotesEditor(file: file) }
            .defaultSize(width: 760, height: 520)
            .defaultPosition(.center)

        NormalToolbarStyleWindows()
        SplitToolbarStyleWindows()
    }
}

/// Normal window in every `windowToolbarStyle(_:)` variant.
private struct NormalToolbarStyleWindows: Scene {
    var body: some Scene {
        Window(GalleryCatalog.title("Normal (automatic)"), id: "normal-automatic") { AutomaticToolbarExample() }
            .defaultSize(width: 680, height: 420).defaultPosition(.center).windowToolbarStyle(.automatic)
        Window(GalleryCatalog.title("Normal (unified)"), id: "normal-unified") { AutomaticToolbarExample() }
            .defaultSize(width: 680, height: 420).defaultPosition(.center).windowToolbarStyle(.unified)
        Window(GalleryCatalog.title("Normal (unified, no title)"), id: "normal-unified-no-title") { AutomaticToolbarExample() }
            .defaultSize(width: 680, height: 420).defaultPosition(.center).windowToolbarStyle(.unified(showsTitle: false))
        Window(GalleryCatalog.title("Normal (unified compact)"), id: "normal-compact") { AutomaticToolbarExample() }
            .defaultSize(width: 680, height: 420).defaultPosition(.center).windowToolbarStyle(.unifiedCompact)
        Window(GalleryCatalog.title("Normal (unified compact, no title)"), id: "normal-compact-no-title") { AutomaticToolbarExample() }
            .defaultSize(width: 680, height: 420).defaultPosition(.center).windowToolbarStyle(.unifiedCompact(showsTitle: false))
        Window(GalleryCatalog.title("Normal (expanded)"), id: "normal-expanded") { AutomaticToolbarExample() }
            .defaultSize(width: 680, height: 420).defaultPosition(.center).windowToolbarStyle(.expanded)
    }
}

/// `NavigationSplitView` window in every `windowToolbarStyle(_:)` variant.
private struct SplitToolbarStyleWindows: Scene {
    var body: some Scene {
        Window(GalleryCatalog.title("SplitView (automatic)"), id: "split-automatic") { DesktopDemoExample() }
            .defaultSize(width: 1100, height: 460).defaultPosition(.center).windowToolbarStyle(.automatic)
        Window(GalleryCatalog.title("SplitView (unified)"), id: "split-unified") { DesktopDemoExample() }
            .defaultSize(width: 1100, height: 460).defaultPosition(.center).windowToolbarStyle(.unified)
        Window(GalleryCatalog.title("SplitView (unified, no title)"), id: "split-unified-no-title") { DesktopDemoExample() }
            .defaultSize(width: 1100, height: 460).defaultPosition(.center).windowToolbarStyle(.unified(showsTitle: false))
        Window(GalleryCatalog.title("SplitView (unified compact)"), id: "split-compact") { DesktopDemoExample() }
            .defaultSize(width: 1100, height: 460).defaultPosition(.center).windowToolbarStyle(.unifiedCompact)
        Window(GalleryCatalog.title("SplitView (unified compact, no title)"), id: "split-compact-no-title") { DesktopDemoExample() }
            .defaultSize(width: 1100, height: 460).defaultPosition(.center).windowToolbarStyle(.unifiedCompact(showsTitle: false))
        Window(GalleryCatalog.title("SplitView (expanded)"), id: "split-expanded") { DesktopDemoExample() }
            .defaultSize(width: 1100, height: 460).defaultPosition(.center).windowToolbarStyle(.expanded)
    }
}

/// Which category and component are selected, and what the search field says.
final class GalleryNavigation: ObservableObject {
    @Published var category = "All"
    @Published var search = ""
    let selection: GallerySelection

    init(selection: GallerySelection) {
        self.selection = selection
    }

    func select(_ page: String) {
        selection.selected = page
    }

    func selectCategory(_ category: String) {
        self.category = category
        selection.selected = ""
    }

    /// The components of the chosen category that match the search.
    var visibleComponents: [GalleryComponent] {
        GalleryCatalog.components.filter { component in
            (category == "All" || component.group == category)
                && (search.isEmpty || component.name.localizedCaseInsensitiveContains(search)
                    || component.summary.localizedCaseInsensitiveContains(search))
        }
    }
}

/// What the alert of the gallery asks and what was answered. Apart from `GalleryNavigation` so that opening the dialog does
/// not rebuild the columns, and choosing a page does not rebuild the root.
final class GalleryDialog: ObservableObject {
    @Published var showsDialog = false
    @Published var dialogAnswer = "none yet"
}

/// The gallery, in three columns like a macOS app: categories, the components of one, and the chosen component's page.
///
/// The root reads no navigation state itself: each column is a view of its own that reads what it shows, so choosing a
/// category or a component builds those columns and not the whole window.
struct ContentView: View {
    @EnvironmentObject var dialog: GalleryDialog
    // The gallery opens dark, with the switch on.
    @State private var isDarkMode = true

    var body: some View {
        NavigationSplitView {
            GallerySidebar()
                .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 280)
        } content: {
            GalleryContentColumn()
                .navigationSplitViewColumnWidth(330)
        } detail: {
            GalleryDetailColumn()
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Toggle("Dark mode", isOn: $isDarkMode).toggleStyle(.switch)
            }
        }
        .modifier(GalleryTitle())
        .preferredColorScheme(isDarkMode ? .dark : .light)
        .alert("Save your work?", isPresented: Binding(get: { dialog.showsDialog }, set: { dialog.showsDialog = $0 })) {
            Button("Save") { dialog.dialogAnswer = "Save" }
            Button("Don't save") { dialog.dialogAnswer = "Don't save" }
            Button("Cancel", role: .cancel) { dialog.dialogAnswer = "Cancel" }
        } message: {
            Text("If you don't save, your changes will be lost.")
        }
    }
}

/// The title of the window: the build and the chosen component. On the whole split view, because SwiftUI does not follow
/// the changes of a title set in the detail column. A modifier of its own, so a choice does not rebuild the root.
private struct GalleryTitle: ViewModifier {
    @EnvironmentObject var selection: GallerySelection

    func body(content: Content) -> some View {
        content.navigationTitle(GalleryCatalog.title(selection.selected))
    }
}

/// The middle column: the components of the chosen category.
struct GalleryContentColumn: View {
    @EnvironmentObject var navigation: GalleryNavigation

    var body: some View {
        if navigation.category.isEmpty {
            ContentUnavailableView("Select a Category", systemImage: "sidebar.left",
                description: Text("Choose a category from the sidebar to see its items."))
        } else {
            GalleryComponentList()
        }
    }
}

/// The detail column: the page of the chosen component.
struct GalleryDetailColumn: View {
    @EnvironmentObject var selection: GallerySelection

    var body: some View {
        GalleryDetailPage(selected: selection.selected)
    }
}

private struct GalleryDetailPage: View {
    let selected: String

    private var component: GalleryComponent? {
        GalleryCatalog.components.first { $0.name == selected }
    }

    var body: some View {
        if let component {
            VStack(alignment: .leading, spacing: 0) {
                GalleryDetailHeader(component: component)
                ScrollView {
                    page(component.name)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 24)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .id(component.name)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            ContentUnavailableView("Select a component", systemImage: "square.grid.2x2")
        }
    }

    @ViewBuilder
    private func page(_ name: String) -> some View {
        if name == "Buttons" {
            ButtonView()
        } else if name == "Toggle" {
            ToggleView()
        } else if name == "Picker" {
            PickerView()
        } else if name == "Slider" {
            SliderView()
        } else if name == "Stepper" {
            StepperView()
        } else if name == "Commands" {
            CommandsView()
        } else if name == "Hosting" {
            HostingView()
        } else if name == "NativeImages" {
            NativeImagesView()
        } else if name == "PlatformViews" {
            PlatformViewsView()
        } else if name == "Menu" {
            MenuView()
        } else if name == "TextField" {
            TextFieldView()
        } else if name == "Text" {
            TextView()
        } else if name == "SecureField" {
            SecureFieldView()
        } else if name == "DragAndDrop" {
            DragAndDropView()
        } else if name == "ContextMenu" {
            ContextMenuView()
        } else if name == "Help" {
            HelpView()
        } else if name == "Shapes" {
            ShapesView()
        } else if name == "OutlineGroup" {
            OutlineGroupView()
        } else if name == "GeometryReader" {
            GeometryReaderView()
        } else if name == "ScrollViewReader" {
            ScrollViewReaderView()
        } else if name == "Chart" {
            ChartDemoView()
        } else if name == "Inspector" {
            InspectorView()
        } else if name == "TimelineView" {
            TimelineViewDemo()
        } else if name == "AsyncImage" {
            AsyncImageDemo()
        } else if name == "FileImporter" {
            FileImporterDemo()
        } else if name == "MultiDatePicker" {
            MultiDatePickerDemo()
        } else if name == "Grid" {
            GridDemo()
        } else if name == "Effects" {
            EffectsView()
        } else if name == "Lifecycle" {
            LifecycleDemo()
        } else if name == "CustomStyles" {
            CustomStylesView()
        } else if name == "Gestures" {
            GesturesView()
        } else if name == "Link" {
            LinkView()
        } else if name == "Form" {
            FormView()
        } else if name == "GroupBox" {
            GroupBoxView()
        } else if name == "Gauge" {
            GaugeView()
        } else if name == "ViewThatFits" {
            ViewThatFitsView()
        } else if name == "SafeAreaInset" {
            SafeAreaInsetView()
        } else if name == "TextEditor" {
            TextEditorView()
        } else if name == "ProgressView" {
            ProgressViewView()
        } else if name == "DisclosureGroup" {
            DisclosureGroupView()
        } else if name == "DatePicker" {
            DatePickerView()
        } else if name == "Image" {
            ImageView()
        } else if name == "Symbols" {
            SymbolsView()
        } else if name == "Alert" {
            AlertView()
        } else if name == "Popover" {
            PopoverView()
        } else if name == "Sheet" {
            SheetView()
        } else if name == "Toolbar" {
            ToolbarView()
        } else if name == "List" {
            ContainerListView()
        } else if name == "ScrollView" {
            ContainerScrollView()
        } else if name == "LazyVStack" {
            ContainerLazyVStackView()
        } else if name == "LazyHStack" {
            ContainerLazyHStackView()
        } else if name == "LazyVGrid" {
            ContainerLazyVGridView()
        } else if name == "LazyHGrid" {
            ContainerLazyHGridView()
        } else if name == "ColorPicker" {
            ColorPickerView()
        } else if name == "NavigationStack" {
            NavigationStackView()
        } else if name == "TabView" {
            TabViewView()
        } else if name == "Table" {
            TableView()
        } else if name == "Animation" {
            AnimationView()
        } else if name == "Window" {
            WindowView()
        } else if name == "Data" {
            DataDemoView()
        } else {
            Text("Select a component")
        }
    }
}

/// A standalone 10,000-row scene for repeatable scroll profiling (`GALLERY_BENCHMARK=list`).
private struct ListPerformanceBenchmarkView: View {
    var body: some View {
        List {
            ForEach(1...10_000, id: \.self) { row in
                Text("Record \(row)")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(height: 600)
    }
}

/// The component the page shows. Apart from `GalleryNavigation` (category and search) so that choosing a component does not
/// rebuild the list of components, which would lose its scroll position.
final class GallerySelection: ObservableObject {
    @Published var selected = ProcessInfo.processInfo.environment["GALLERY_PAGE"] ?? ""
}
