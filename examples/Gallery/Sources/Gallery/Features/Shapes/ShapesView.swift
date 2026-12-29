// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// A triangle, drawn from a path: the frame it is given decides its size.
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

struct ShapesView: View {
    @State private var triangleTaps = 0
    @State private var ringTaps = 0
    @State private var triangleHovered = false
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("Ellipse, Circle and Capsule") {
                HStack(spacing: 16) {
                    Ellipse().fill(.orange).frame(width: 110, height: 56)
                    Circle().fill(.accent).frame(width: 56, height: 56)
                    Capsule().fill(.green).frame(width: 110, height: 56)
                }
            }

            ControlExample("Uneven rounded corners") {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 16) {
                        UnevenRoundedRectangle(topLeadingRadius: 28, bottomTrailingRadius: 28, style: .circular)
                            .fill(.accent).frame(width: 120, height: 72)
                        UnevenRoundedRectangle(cornerRadii: RectangleCornerRadii(
                            topLeading: 28, bottomLeading: 8, bottomTrailing: 28, topTrailing: 8))
                            .stroke(.orange, lineWidth: 3).frame(width: 120, height: 72)
                        UnevenRoundedRectangle(topLeadingRadius: 200, bottomLeadingRadius: 80,
                                               bottomTrailingRadius: 20, topTrailingRadius: 60)
                            .fill(.green).frame(width: 120, height: 72)
                    }
                    Text("Independent corner radii").padding(16)
                        .background(.cardSecondary, in: UnevenRoundedRectangle(
                            topLeadingRadius: 20, bottomTrailingRadius: 20))
                    Text("Shape background closure").padding(16)
                        .background {
                            UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 8).fill(.cardSecondary)
                        }
                }
            }

            ControlExample("Clipping with custom shapes") {
                HStack(spacing: 16) {
                    ZStack {
                        LinearGradient(colors: [.blue, .green], startPoint: .topLeading, endPoint: .bottomTrailing)
                        Text("Uneven clip").foregroundColor(.white)
                    }
                    .frame(width: 160, height: 96)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 40, bottomTrailingRadius: 40))

                    LinearGradient(colors: [.orange, .red], startPoint: .top, endPoint: .bottom)
                        .frame(width: 120, height: 96)
                        .clipShape(Triangle())

                    Rectangle().fill(.green).frame(width: 120, height: 96)
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32))
                        .clipShape(Triangle())
                }
            }

            ControlExample("Inset shapes and inner borders") {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 16) {
                        Rectangle().strokeBorder(.accent, lineWidth: 10).frame(width: 100, height: 72)
                        RoundedRectangle(cornerRadius: 24).strokeBorder(.orange, lineWidth: 10)
                            .frame(width: 100, height: 72)
                        Ellipse().strokeBorder(.green, lineWidth: 10).frame(width: 100, height: 72)
                        Capsule().strokeBorder(lineWidth: 8).frame(width: 100, height: 72)
                    }
                    HStack(spacing: 16) {
                        UnevenRoundedRectangle(topLeadingRadius: 32, bottomTrailingRadius: 24, style: .circular)
                            .strokeBorder(.blue, lineWidth: 10).frame(width: 130, height: 80)
                        UnevenRoundedRectangle(topLeadingRadius: 32, bottomTrailingRadius: 24, style: .circular)
                            .inset(by: 6).inset(by: 4)
                            .fill(.orange).frame(width: 130, height: 80)
                    }
                }
            }

            ControlExample("Stroke styles") {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 16) {
                        RoundedRectangle(cornerRadius: 20)
                            .strokeBorder(.blue, style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [8, 6]))
                            .frame(width: 130, height: 80)
                        UnevenRoundedRectangle(topLeadingRadius: 28, bottomTrailingRadius: 20)
                            .strokeBorder(.orange, style: StrokeStyle(lineWidth: 4, dash: [12, 4, 2], dashPhase: 5))
                            .frame(width: 130, height: 80)
                        Rectangle().strokeBorder(.green, lineWidth: 3, antialiased: false)
                            .frame(width: 100, height: 80)
                    }
                    Canvas { context, _ in
                        for index in 0..<3 {
                            let x = Double(index) * 140 + 12
                            var path = Path()
                            path.move(to: CGPoint(x: x, y: 54))
                            path.addLine(to: CGPoint(x: x + 48, y: 12))
                            path.addLine(to: CGPoint(x: x + 96, y: 54))
                            context.stroke(path, with: .color(.accent), style: StrokeStyle(
                                lineWidth: 8, lineCap: index == 0 ? .butt : index == 1 ? .round : .square,
                                lineJoin: index == 0 ? .miter : index == 1 ? .round : .bevel))
                        }
                    }.frame(height: 72)
                }
            }

            ControlExample("Gradient strokes") {
                HStack(spacing: 16) {
                    RoundedRectangle(cornerRadius: 24)
                        .strokeBorder(LinearGradient(colors: [.blue, .purple, .red],
                                                     startPoint: .leading, endPoint: .trailing), lineWidth: 10)
                        .frame(width: 140, height: 90)
                    UnevenRoundedRectangle(topLeadingRadius: 32, bottomTrailingRadius: 24)
                        .strokeBorder(RadialGradient(colors: [.yellow, .orange, .red], center: .center,
                                                     startRadius: 0, endRadius: 70),
                                      style: StrokeStyle(lineWidth: 6, lineCap: .round, dash: [10, 6]))
                        .frame(width: 140, height: 90)
                    Ellipse().strokeBorder(.ellipticalGradient(colors: [.white, .blue]), lineWidth: 10)
                        .frame(width: 140, height: 90)
                }
            }

            ControlExample("Fill rules and clipping holes") {
                HStack(alignment: .top, spacing: 16) {
                    VStack {
                        Text("Non-zero")
                        NestedContours().fill(.blue).frame(width: 110, height: 90)
                    }
                    VStack {
                        Text("Even-odd")
                        NestedContours().fill(LinearGradient(colors: [.blue, .green],
                            startPoint: .leading, endPoint: .trailing), style: FillStyle(eoFill: true))
                            .frame(width: 110, height: 90)
                    }
                    VStack {
                        Text("Clipping hole")
                        LinearGradient(colors: [.orange, .red], startPoint: .top, endPoint: .bottom)
                            .frame(width: 110, height: 90)
                            .clipShape(NestedContours(), style: FillStyle(eoFill: true))
                    }
                    VStack {
                        Text("Aliased")
                        Triangle().fill(.orange, style: FillStyle(antialiased: false))
                            .frame(width: 110, height: 90)
                    }
                }
            }

            ControlExample("Clipping to the view bounds") {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Default rectangular clipping")
                        .font(.system(size: 24)).fixedSize()
                        .frame(width: 180, height: 36, alignment: .leading)
                        .clipped()
                        .border(.separator)
                    Text("Antialiased rectangular clipping")
                        .font(.system(size: 24)).fixedSize()
                        .frame(width: 180, height: 36, alignment: .leading)
                        .clipped(antialiased: true)
                        .border(.separator)
                    LinearGradient(colors: [.blue, .green], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 180, height: 72)
                        .scaleEffect(1.4)
                        .clipped(antialiased: true)
                }
            }

            ControlExample("Content shape interaction") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 24) {
                        AnyView(Triangle().fill(triangleHovered ? .green : .accent)
                            .frame(width: 120, height: 90)
                            .contentShape(Triangle()))
                            .padding(12)
                            .frame(width: 160, height: 120)
                            .onTapGesture { triangleTaps += 1 }
                            .onHover { triangleHovered = $0 }
                            .contextMenu { Button("Reset triangle count") { triangleTaps = 0 } }
                        NestedContours().fill(.orange, style: FillStyle(eoFill: true))
                            .frame(width: 120, height: 90)
                            .onTapGesture { ringTaps += 1 }
                            .contentShape(NestedContours(), eoFill: true)
                    }
                    Text("Triangle taps: \(triangleTaps) · Ring taps: \(ringTaps)")
                    Text("The triangle corners, its padding and the ring hole ignore clicks.")
                        .foregroundColor(.secondary)
                }
            }

            ControlExample("Path containment") {
                VStack(alignment: .leading, spacing: 8) {
                    let bounds = CGRect(origin: CGPoint(x: 0, y: 0), size: CGSize(width: 110, height: 90))
                    let path = NestedContours().path(in: bounds)
                    let center = CGPoint(x: 55, y: 45)
                    Text("Center with non-zero rule: \(path.contains(center))")
                    Text("Center with even-odd rule: \(path.contains(center, eoFill: true))")
                    Text("Outer band with even-odd rule: \(path.contains(CGPoint(x: 8, y: 8), eoFill: true))")
                    Text("Outside the path: \(path.contains(CGPoint(x: 130, y: 45)))")
                    let ellipse = Path(ellipseIn: bounds)
                    Text("Ellipse center: \(ellipse.contains(center))")
                    Text("Ellipse corner: \(ellipse.contains(CGPoint(x: 1, y: 1)))")
                }
            }

            ControlExample("A shape of your own, from a Path") {
                HStack(spacing: 16) {
                    Triangle().fill(.red).frame(width: 64, height: 56)
                    Triangle().stroke(.accent, lineWidth: 3).frame(width: 64, height: 56)
                }
            }

            ControlExample("Radial, elliptical and angular gradients") {
                HStack(spacing: 16) {
                    Circle().fill(RadialGradient(colors: [.white, .blue], center: .center, startRadius: 0, endRadius: 36))
                        .frame(width: 72, height: 72)
                    Ellipse().fill(.ellipticalGradient(colors: [.white, .blue]))
                        .frame(width: 144, height: 72)
                    AngularGradient(colors: [.red, .yellow, .green, .blue, .red], center: .center)
                        .frame(width: 72, height: 72)
                        .clipShape(Circle())
                }
            }

            ControlExample("A Canvas draws by hand") {
                Canvas { context, size in
                    let middle = size.height / 2
                    var wave = Path()
                    wave.move(to: CGPoint(x: 0, y: middle))
                    for x in stride(from: 0.0, through: size.width, by: 3) {
                        wave.addLine(to: CGPoint(x: x, y: middle + sin(x / 14) * (size.height / 2 - 6)))
                    }
                    context.stroke(wave, with: .color(.accent), lineWidth: 2)
                    var pie = Path()
                    pie.move(to: CGPoint(x: 40, y: middle))
                    pie.addArc(center: CGPoint(x: 40, y: middle), radius: 24, startAngle: .radians(0), endAngle: .radians(4.2), clockwise: false)
                    pie.closeSubpath()
                    context.fill(pie, with: .color(.orange))
                }
                .frame(height: 90)
            }
        }
    }
}

private struct NestedContours: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        if rect.size.width > 36 && rect.size.height > 36 {
            path.addRect(CGRect(origin: CGPoint(x: rect.origin.x + 18, y: rect.origin.y + 18),
                                    size: CGSize(width: rect.size.width - 36, height: rect.size.height - 36)))
        }
        return path
    }
}
