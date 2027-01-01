#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif
import Foundation

/// A scene of the benchmark: the same views in SwiftUI and in AtomicUI, drawn for a tick.
struct BenchScene {
    let name: String
    let what: String
    let make: (Int) -> AnyView
}

let palette: [Color] = [.red, .orange, .yellow, .green, .mint, .teal, .cyan, .blue, .indigo, .purple]

let scenes: [BenchScene] = [
    BenchScene(name: "grid", what: "1000 cells (25 x 40), every cell changes") { tick in AnyView(GridScene(tick: tick)) },
    BenchScene(name: "list", what: "2000 rows, one row changes") { tick in AnyView(ListScene(tick: tick)) },
    BenchScene(name: "text", what: "300 lines of styled text, one line changes") { tick in AnyView(TextScene(tick: tick)) },
    BenchScene(name: "shapes", what: "600 circles, all move") { tick in AnyView(ShapesScene(tick: tick)) },
    BenchScene(name: "nested", what: "a tree 6 deep, 3 wide (729 leaves), the leaves change") { tick in AnyView(NestedScene(tick: tick)) },
    BenchScene(name: "controls", what: "200 controls (toggles, sliders, buttons, fields), some change") { tick in AnyView(ControlsScene(tick: tick)) },
]

struct GridScene: View {
    let tick: Int
    var body: some View {
        VStack(spacing: 2) {
            ForEach(0..<25, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(0..<40, id: \.self) { column in
                        let value = (row * 40 + column + tick) % 100
                        Text("\(value)")
                            .font(.system(size: 9))
                            .frame(width: 18, height: 18)
                            .background(palette[value % palette.count].opacity(0.5))
                    }
                }
            }
        }
    }
}

struct ListScene: View {
    let tick: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<2000, id: \.self) { index in
                HStack {
                    Image(systemName: index % 3 == 0 ? "star.fill" : "circle")
                    Text("Row \(index)")
                    Spacer()
                    Text(index == tick % 2000 ? "selected" : "")
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 8)
                .frame(height: 22)
            }
        }
        .frame(width: 800, height: 600, alignment: .top)
        .clipped()
    }
}

struct TextScene: View {
    let tick: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(0..<300, id: \.self) { index in
                Text(index == tick % 300 ? "Changed line \(tick) with some more words" : "Line \(index): the quick brown fox jumps over the lazy dog")
                    .font(index % 4 == 0 ? .headline : index % 4 == 1 ? .body : index % 4 == 2 ? .caption : .title3)
                    .fontWeight(index % 5 == 0 ? .bold : .regular)
                    .italic(index % 7 == 0)
            }
        }
        .frame(width: 800, height: 600, alignment: .top)
        .clipped()
    }
}

struct ShapesScene: View {
    let tick: Int
    var body: some View {
        ZStack {
            ForEach(0..<600, id: \.self) { index in
                let angle = Double(index) * 0.37 + Double(tick) * 0.05
                let radius = 40 + Double(index % 50) * 5
                Circle()
                    .fill(palette[index % palette.count])
                    .frame(width: 8, height: 8)
                    .offset(x: cos(angle) * radius, y: sin(angle) * radius)
            }
        }
        .frame(width: 800, height: 600)
    }
}

struct NestedScene: View {
    let tick: Int
    var body: some View { Branch(depth: 6, path: 0, tick: tick) }
}

struct Branch: View {
    let depth: Int
    let path: Int
    let tick: Int
    var body: some View {
        if depth == 0 {
            Text("\((path + tick) % 10)")
                .font(.system(size: 8))
                .padding(1)
                .background(palette[(path + tick) % palette.count].opacity(0.4))
        } else if depth % 2 == 0 {
            HStack(spacing: 1) {
                ForEach(0..<3, id: \.self) { child in Branch(depth: depth - 1, path: path * 3 + child, tick: tick) }
            }
            .padding(1)
        } else {
            VStack(spacing: 1) {
                ForEach(0..<3, id: \.self) { child in Branch(depth: depth - 1, path: path * 3 + child, tick: tick) }
            }
            .padding(1)
        }
    }
}

struct ControlsScene: View {
    let tick: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(0..<50, id: \.self) { row in
                HStack(spacing: 8) {
                    Toggle("On \(row)", isOn: .constant((row + tick) % 2 == 0))
                    Slider(value: .constant(Double((row * 7 + tick) % 100) / 100))
                        .frame(width: 120)
                    Button("Button \(row)") {}
                    TextField("Field", text: .constant(row == tick % 50 ? "changed \(tick)" : "text \(row)"))
                        .frame(width: 140)
                }
            }
        }
        .frame(width: 800, height: 600, alignment: .top)
        .clipped()
    }
}
