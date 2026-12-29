// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// A section in the demo sidebar.
struct GalleryGroup {
    let title: String
    let symbolName: String
    let pages: [String]
}

enum GalleryCatalog {
    static let home = "Home"

    static var allPages: [String] { groups.flatMap { $0.pages }.sorted() }

    static let groups: [GalleryGroup] = [
        GalleryGroup(title: "Input", symbolName: "checkmark.circle", pages: [
            "Buttons", "CustomStyles", "DragAndDrop", "Gestures", "Link", "Picker", "Slider", "Stepper", "Toggle",
        ]),
        GalleryGroup(title: "Menus", symbolName: "list.bullet", pages: ["Commands", "Menu", "Toolbar"]),
        GalleryGroup(title: "Presentation", symbolName: "doc.on.doc", pages: ["Alert", "ContextMenu", "Effects", "FileImporter", "Help", "Popover", "Sheet"]),
        GalleryGroup(title: "Date & Time", symbolName: "calendar", pages: ["DatePicker", "MultiDatePicker"]),
        GalleryGroup(title: "Layout", symbolName: "square.grid.2x2", pages: ["DisclosureGroup", "Form", "GeometryReader", "Grid", "Inspector", "GroupBox", "NavigationStack", "OutlineGroup", "SafeAreaInset", "ScrollViewReader", "TabView", "Table", "ViewThatFits"]),
        GalleryGroup(title: "Color", symbolName: "circle.lefthalf.filled", pages: ["ColorPicker"]),
        GalleryGroup(title: "Media", symbolName: "photo", pages: ["AsyncImage", "Image", "Shapes"]),
        GalleryGroup(title: "Symbols", symbolName: "star", pages: ["Symbols"]),
        GalleryGroup(title: "Containers", symbolName: "square.stack", pages: [
            "List", "ScrollView", "LazyVStack", "LazyHStack", "LazyVGrid", "LazyHGrid",
        ]),
        GalleryGroup(title: "Status", symbolName: "info.circle", pages: ["Chart", "Gauge", "ProgressView", "TimelineView"]),
        GalleryGroup(title: "Text", symbolName: "doc.text", pages: ["Text", "SecureField", "TextEditor", "TextField"]),
        GalleryGroup(title: "Animation", symbolName: "clock", pages: ["Animation", "Lifecycle"]),
        GalleryGroup(title: "Data", symbolName: "cylinder", pages: ["Data"]),
        GalleryGroup(title: "Windows", symbolName: "folder", pages: ["Hosting", "NativeImages", "PlatformViews", "Window"]),
    ]

    static func summary(of page: String) -> String {
        switch page {
        case home: "Examples of the controls of SwiftUI."
        case "Buttons": "Button styles for primary, secondary, borderless, and link actions."
        case "Toggle": "A Boolean control with checkbox, switch, and button presentations."
        case "Picker": "Choose one value from a menu, radio group, or segmented control."
        case "Stepper": "Increment or decrement a value."
        case "Slider": "Choose a value from a continuous or stepped range."
        case "ProgressView": "Show ongoing or measurable progress."
        case "Gauge": "Show a value inside a range."
        case "Link": "Open a web page or an address from text."
        case "DragAndDrop": "Drag a view and drop it on another."
        case "GroupBox": "Group related content under a title."
        case "Form": "Collect the controls that edit a set of values, in sections."
        case "ViewThatFits": "Show the first of several views that fits the available width."
        case "SafeAreaInset": "Keep edge content visible while the modified view uses the remaining space."
        case "TextEditor": "Edit several lines of plain text."
        case "DisclosureGroup": "Show or hide a group of related content."
        case "Commands": "Run actions from the menu bar with the keyboard, from any window."
        case "Hosting": "Host a controller and a menu whose items come from views."
        case "NativeImages": "Images of AtomicKit shown by the views, templates included."
        case "PlatformViews": "Host a native view or controller that draws and takes clicks."
        case "Menu": "Present a list of commands from a button."
        case "Alert": "Present a message or ask for confirmation."
        case "Gestures": "React to clicks, double clicks and long presses."
        case "CustomStyles": "Your own styles for buttons, toggles, labels and control groups."
        case "Lifecycle": "Run work when a view appears and disappears."
        case "Effects": "Shadow, zIndex, clipping and hit testing."
        case "Grid": "Lay out rows of cells with aligned columns."
        case "MultiDatePicker": "Choose several days on a calendar (drawn by the gallery: SwiftUI has it only on iOS)."
        case "FileImporter": "Choose files or folders with the system dialog."
        case "AsyncImage": "Load a picture from a URL."
        case "TimelineView": "Update content on a schedule."
        case "Inspector": "Show properties in a side panel."
        case "Chart": "Plot data as bars, lines and areas."
        case "OutlineGroup": "Show a tree whose rows expand."
        case "GeometryReader": "Read the size a view was offered."
        case "ScrollViewReader": "Scroll to a view from code."
        case "Shapes": "Draw ellipses, your own shapes and canvases."
        case "ContextMenu": "Show commands on a secondary click."
        case "Help": "Explain a control with a tip."
        case "Popover": "Present related content beside its source control."
        case "Sheet": "Present a focused modal task."
        case "Toolbar": "Place actions above a view."
        case "Image": "Load, resize, and render bitmap images."
        case "Symbols": "Browse SF Symbols by name."
        case "DatePicker": "Choose a date, a time, or both."
        case "List": "Display selectable, hierarchical, and large collections of rows."
        case "ScrollView": "Scroll content in either direction, independently of other scroll views."
        case "LazyVStack": "Create vertical stack items as they approach the viewport."
        case "LazyHStack": "Create horizontal stack items as they approach the viewport."
        case "LazyVGrid": "Arrange items in a vertically scrolling, lazily created grid."
        case "LazyHGrid": "Arrange items in a horizontally scrolling, lazily created grid."
        case "SecureField": "Enter protected text."
        case "Text": "Display text with typographic styles and layout."
        case "TextField": "Enter and edit a single line of text."
        case "Animation": "Animate with withAnimation, transactions, phases, keyframes and matched geometry."
        case "NavigationStack": "Push views onto a stack and come back with a back button."
        case "TabView": "Switch between top-level pages with a macOS-style tab bar."
        case "Table": "Display identifiable records in aligned columns and select a row."
        case "ColorPicker": "Choose a color from a grid, a spectrum or sliders."
        case "Window": "Open and manage app windows."
        case "Data": "Persist @Model objects with @Query, many-to-many tags, Undo/Redo, and History."
        default: ""
        }
    }
}

extension GalleryCatalog {
    /// The sidebar icon of a page: its own when it has one, otherwise the one of its group.
    static func symbol(of page: String, in group: GalleryGroup) -> String {
        switch page {
        case "Buttons": "checkmark.circle"
        case "Toggle": "circle.lefthalf.filled"
        case "Picker": "list.bullet"
        case "Slider": "slider.horizontal.3"
        case "Stepper": "plus"
        case "Commands": "keyboard"
        case "Hosting": "menu.rectangle"
        case "NativeImages": "photo.on.rectangle.angled"
        case "PlatformViews": "square.3.layers.3d"
        case "Menu": "ellipsis"
        case "Toolbar": "menubar.rectangle"
        case "Alert": "exclamationmark.triangle"
        case "Gestures": "hand.tap"
        case "CustomStyles": "pencil"
        case "Lifecycle": "clock"
        case "Effects": "arrow.up.arrow.down"
        case "Grid": "square.grid.2x2"
        case "MultiDatePicker": "calendar"
        case "FileImporter": "folder"
        case "AsyncImage": "photo"
        case "TimelineView": "clock"
        case "Inspector": "info.circle"
        case "Chart": "circle.lefthalf.filled"
        case "OutlineGroup": "list.bullet"
        case "GeometryReader": "arrow.up.left.and.arrow.down.right"
        case "ScrollViewReader": "arrow.up.arrow.down"
        case "Shapes": "scribble"
        case "ContextMenu": "list.bullet"
        case "Help": "info.circle"
        case "Popover": "info.circle"
        case "Sheet": "doc.on.doc"
        case "DatePicker": "calendar"
        case "DisclosureGroup": "chevron.right"
        case "Image": "photo"
        case "Symbols": "star"
        case "List": "list.bullet"
        case "ScrollView": "arrow.up.arrow.down"
        case "LazyVStack": "square.stack"
        case "LazyHStack": "square.stack"
        case "LazyVGrid": "square.grid.2x2"
        case "LazyHGrid": "square.grid.2x2"
        case "ProgressView": "clock"
        case "Gauge": "circle.lefthalf.filled"
        case "Link": "chevron.right"
        case "DragAndDrop": "arrow.up.arrow.down"
        case "GroupBox": "folder"
        case "Form": "pencil"
        case "ViewThatFits": "square.grid.2x2"
        case "TextEditor": "pencil"
        case "Text": "doc.text"
        case "SecureField": "lock"
        case "TextField": "pencil"
        case "Animation": "arrow.clockwise"
        case "NavigationStack": "chevron.right"
        case "TabView": "doc.text"
        case "Table": "tablecells"
        case "ColorPicker": "circle.lefthalf.filled"
        case "Window": "square.grid.2x2"
        case "Data": "cylinder"
        default: group.symbolName
        }
    }
}
