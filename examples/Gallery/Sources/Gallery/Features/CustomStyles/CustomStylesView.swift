// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

private struct PillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 16).padding(.vertical, 6)
            .background(configuration.isPressed ? Color.orange : Color.accent)
            .foregroundColor(.white)
            .cornerRadius(14)
    }
}

private struct TickToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(action: { configuration.isOn.toggle() }, label: {
            HStack(spacing: 6) {
                Image(systemName: configuration.isOn ? "checkmark" : "xmark")
                configuration.label
            }
        })
        .buttonStyle(.plain)
    }
}

private struct DoubleClickButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(.cardSecondary).border(.accent).cornerRadius(8)
            .onTapGesture(count: 2) { configuration.trigger() }
    }
}

private struct OutlinedPrimitiveButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(configuration).buttonStyle(.bordered)
            .padding(4).border(.accent).cornerRadius(8)
    }
}

private struct StackedLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 4) { configuration.icon; configuration.title }
    }
}

private struct TitledControlGroupStyle: ControlGroupStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            configuration.label.font(.caption).foregroundColor(.secondary)
            ControlGroup(configuration)
        }
    }
}

struct CustomStylesView: View {
    @State private var saves = 0
    @State private var done = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("ButtonStyle: your own look; isPressed follows the pointer") {
                Button("Save") { saves += 1 }.buttonStyle(PillButtonStyle())
                Text("Saved \(saves) times").foregroundStyle(.secondary)
            }
            ControlExample("ToggleStyle") {
                Toggle("Done", isOn: $done).toggleStyle(TickToggleStyle())
            }
            ControlExample("PrimitiveButtonStyle") {
                HStack(spacing: 16) {
                    Button("Double-click to save") { saves += 1 }
                        .buttonStyle(DoubleClickButtonStyle())
                    Button("Standard activation") { saves += 1 }
                        .buttonStyle(OutlinedPrimitiveButtonStyle())
                }
                Text("Saved \(saves) times").foregroundColor(.secondary)
            }
            ControlExample("Button border shapes") {
                HStack(spacing: 16) {
                    Button("Capsule") { saves += 1 }
                    Button("Rounded") { saves += 1 }
                        .buttonBorderShape(.roundedRectangle(radius: 12))
                    Button("+") { saves += 1 }.frame(width: 36, height: 36)
                        .buttonBorderShape(.circle)
                        .accessibilityLabel("Add")
                    Button("Automatic") { saves += 1 }.buttonBorderShape(.automatic)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
            }
            ControlExample("LabelStyle") {
                Label("Favorites", systemImage: "star").labelStyle(StackedLabelStyle())
            }
            ControlExample("labelsHidden: external labels only") {
                HStack(spacing: 16) {
                    Toggle("Done", isOn: $done)
                    Toggle("Notifications", isOn: $done).toggleStyle(.switch)
                    Toggle("Custom toggle", isOn: $done).toggleStyle(TickToggleStyle())
                    Stepper("Count", value: $saves, in: 0...100)
                    Button("Save") { saves += 1 }
                }
                .labelsHidden()
                Text("Count: \(saves)").foregroundColor(.secondary)
            }
            ControlExample("ControlGroupStyle") {
                ControlGroup("Related actions") {
                    Button("Add") { saves += 1 }
                    Button("Remove") { saves = max(0, saves - 1) }
                }
                .controlGroupStyle(TitledControlGroupStyle())
                Text("Count: \(saves)").foregroundColor(.secondary)
            }
            ControlExample("Materials and Color.opacity") {
                ZStack(alignment: .leading) {
                    HStack(spacing: 0) { Rectangle().fill(Color.red); Rectangle().fill(Color.green); Rectangle().fill(Color.blue) }.frame(height: 56)
                    Text("The quick brown fox jumps over the lazy dog, again and again").font(.title).foregroundColor(.white)
                    HStack(spacing: 8) {
                        Text("ultraThin").padding(8).background(.ultraThinMaterial)
                        Text("regular").padding(8).background(.regularMaterial)
                        Text("thick").padding(8).background(.thickMaterial)
                        Text("accent 30%").padding(8).background(Color.accent.opacity(0.3))
                    }.padding(.leading, 8)
                }
                Text("secondary / tertiary / quaternary")
                    .foregroundStyle(.tertiary)
            }
        }
    }
}
