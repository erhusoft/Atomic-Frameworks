import Foundation

public struct DomainColor: Equatable, Hashable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
}

public enum NodeAppearance {
    public static let presetColors: [(name: String, hex: String)] = [
        (name: "Emerald Green", hex: "#2ECC71"),
        (name: "Red", hex: "#E74C3C"),
        (name: "Orange", hex: "#F5A623"),
        (name: "Teal", hex: "#16876D"),
        (name: "Blue", hex: "#3478F6"),
        (name: "Purple", hex: "#9B51E0"),
        (name: "Gray", hex: "#8E99AA"),
    ]
    public static let presetSymbols: [[String]] = [
        ["cube.fill", "gearshape.fill", "puzzlepiece.fill", "bolt.fill", "tag.fill", "link"],
        ["cylinder.fill", "arrow.triangle.2.circlepath", "magnifyingglass", "wrench.and.screwdriver.fill", "doc.fill"],
    ]

    public static func layer(for module: String) -> CallMapLayer {
        let hash = module.utf8.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
        return CallMapLayer.allCases[Int(hash % UInt64(CallMapLayer.allCases.count))]
    }

    public static func color(from hex: String) -> DomainColor? {
        rgb(from: hex)
    }

    public static func rgb(from hex: String) -> DomainColor? {
        guard hex.utf8.count == 7, hex.first == "#",
              hex.dropFirst().utf8.allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) }),
              let value = UInt32(hex.dropFirst(), radix: 16) else { return nil }
        return DomainColor(
            red: Double((value >> 16) & 255) / 255.0,
            green: Double((value >> 8) & 255) / 255.0,
            blue: Double(value & 255) / 255.0,
            alpha: 1.0
        )
    }

    public static func hex(from color: DomainColor) throws -> String {
        guard [color.red, color.green, color.blue].allSatisfy({ (0...1).contains($0) }) else {
            throw ProjectMap.MapError.invalid("Choose a color representable in sRGB.")
        }
        return String(
            format: "#%02X%02X%02X",
            Int((color.red * 255).rounded()),
            Int((color.green * 255).rounded()),
            Int((color.blue * 255).rounded())
        )
    }

    public static func validate(colorHex: String?, symbolName: String?) throws {
        if let colorHex, rgb(from: colorHex) == nil {
            throw ProjectMap.MapError.invalid("The node color must be a hexadecimal RGB color such as #FF8800.")
        }
        if let symbolName, symbolName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw ProjectMap.MapError.invalid("The SF Symbol name cannot be empty.")
        }
    }
}
