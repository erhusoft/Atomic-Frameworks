import Foundation

public struct ExplorerSearchQuery: Sendable {
    public let query: String
    private let folded: [UInt8]
    private let asciiFast: Bool

    public init(_ query: String) {
        self.query = query
        var folded: [UInt8] = []
        var ascii = true
        for byte in query.utf8 {
            if byte >= 0x80 { ascii = false; break }
            folded.append(Self.lower(byte))
        }
        self.folded = folded
        asciiFast = ascii && !folded.isEmpty && Self.localeMapsASCII
    }

    private static func lower(_ byte: UInt8) -> UInt8 { byte >= 65 && byte <= 90 ? byte + 32 : byte }

    private static var localeMapsASCII: Bool {
        let locale = Locale.current
        return "I".lowercased(with: locale) == "i" && "i".uppercased(with: locale) == "I"
    }

    public func matches(_ text: String) -> Bool {
        guard asciiFast else { return text.localizedCaseInsensitiveContains(query) }
        let answer: Bool? = text.utf8.withContiguousStorageIfAvailable { bytes -> Bool? in
            for byte in bytes where byte >= 0x80 { return nil }
            let count = folded.count
            guard bytes.count >= count else { return false }
            let first = folded[0]
            var start = 0
            while start <= bytes.count - count {
                if Self.lower(bytes[start]) == first {
                    var offset = 1
                    while offset < count && Self.lower(bytes[start + offset]) == folded[offset] { offset += 1 }
                    if offset == count { return true }
                }
                start += 1
            }
            return false
        } ?? nil
        return answer ?? text.localizedCaseInsensitiveContains(query)
    }
}

public enum FlowEventCatalog {
    public static let entryNames: Set<String> = [
        "main", "launch", "run", "start", "applicationDidFinishLaunching",
        "application", "scene", "body",
    ]

    public static func summary(for kind: String) -> String {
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
}

public enum GraphLinkKey {
    public static func make(_ from: String, _ to: String) -> String {
        from + "\u{0}" + to
    }
}
