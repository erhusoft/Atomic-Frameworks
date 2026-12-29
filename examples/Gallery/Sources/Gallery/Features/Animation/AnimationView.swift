// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct AnimationView: View {
    @State private var expanded = false
    @State private var moved = false
    @State private var level = 1
    @State private var showsCard = false
    @State private var isOver = false
    @State private var scopedExpanded = false
    @State private var unscopedExpanded = false
    @State private var transacted = false
    @State private var transactionScoped = false
    @State private var pulses = 0
    @State private var count = 7
    @State private var detailShown = false
    @Namespace private var hero

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("withAnimation: size, color and corners change together") {
                VStack(alignment: .leading, spacing: 12) {
                    Button("Toggle") { withAnimation(.easeInOut(duration: 0.5)) { expanded.toggle() } }
                    RoundedRectangle(cornerRadius: expanded ? 28 : 8)
                        .fill(expanded ? Color.green : Color.blue)
                        .frame(width: expanded ? 280 : 120, height: expanded ? 110 : 56)
                }
            }

            ControlExample("A spring moves a circle and overshoots a little") {
                VStack(alignment: .leading, spacing: 12) {
                    Button("Move") { withAnimation(.spring()) { moved.toggle() } }
                    Circle().fill(Color.orange).frame(width: 36, height: 36).padding(.leading, moved ? 260 : 0)
                }
            }

            ControlExample("animation(_:value:) animates the change of one value") {
                VStack(alignment: .leading, spacing: 12) {
                    Stepper("Level", value: $level, in: 1...5)
                    RoundedRectangle(cornerRadius: 6).fill(Color.purple).frame(width: Double(level) * 56, height: 24)
                        .animation(.easeOut(duration: 0.3), value: level)
                }
            }

            ControlExample("animation(_:value:) is scoped to its view subtree") {
                VStack(alignment: .leading, spacing: 12) {
                    Button("Change both") {
                        scopedExpanded.toggle()
                        unscopedExpanded.toggle()
                    }
                    HStack(alignment: .top, spacing: 20) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Animated")
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.blue)
                                .frame(width: scopedExpanded ? 180 : 72, height: 36)
                                .animation(.easeInOut(duration: 0.5), value: scopedExpanded)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Immediate")
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.orange)
                                .frame(width: unscopedExpanded ? 180 : 72, height: 36)
                        }
                    }
                }
            }

            ControlExample("onHover tells a view when the pointer is over it") {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(isOver ? Color.green : Color.gray)
                        .frame(width: isOver ? 130 : 110, height: 56)
                        .overlay { Text(isOver ? "Pointer is over" : "Hover me").foregroundColor(.white) }
                        .onHover { inside in withAnimation(.easeOut(duration: 0.18)) { isOver = inside } }
                }
            }

            ControlExample("transition(_:) says how a view comes in and goes out") {
                VStack(alignment: .leading, spacing: 12) {
                    Button(showsCard ? "Hide" : "Show") { withAnimation(.snappy) { showsCard.toggle() } }
                    HStack(spacing: 12) {
                        if showsCard {
                            RoundedRectangle(cornerRadius: 10).fill(Color.teal).frame(width: 90, height: 56)
                                .transition(.scale.combined(with: .opacity))
                            RoundedRectangle(cornerRadius: 10).fill(Color.indigo).frame(width: 90, height: 56)
                                .transition(.move(edge: .trailing).combined(with: .opacity))
                            RoundedRectangle(cornerRadius: 10).fill(Color.pink).frame(width: 90, height: 56)
                        }
                    }
                    .frame(height: 56, alignment: .leading)
                }
            }

            ControlExample("withTransaction animates the changes made inside it") {
                VStack(alignment: .leading, spacing: 12) {
                    Button("Toggle") { withTransaction(\.animation, .easeInOut(duration: 0.6)) { transacted.toggle() } }
                    RoundedRectangle(cornerRadius: 6).fill(Color.mint).frame(width: transacted ? 260 : 80, height: 28)
                }
            }

            ControlExample("transaction(_:) changes animations within a subtree") {
                VStack(alignment: .leading, spacing: 12) {
                    Button("Change both") { transactionScoped.toggle() }
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 6).fill(Color.blue)
                            .frame(width: transactionScoped ? 180 : 72, height: 28)
                        RoundedRectangle(cornerRadius: 6).fill(Color.orange)
                            .frame(width: transactionScoped ? 180 : 72, height: 28)
                    }
                    .transaction { $0.animation = .easeInOut(duration: 0.5) }
                }
            }

            ControlExample("PhaseAnimator goes through its phases on its own") {
                PhaseAnimator([false, true]) { grown in
                    Circle().fill(Color.pink).frame(width: grown ? 56 : 28, height: grown ? 56 : 28)
                } animation: { _ in .easeInOut(duration: 0.7) }
                .frame(width: 60, height: 60)
            }

            ControlExample("KeyframeAnimator plays its keyframes when the trigger changes") {
                VStack(alignment: .leading, spacing: 12) {
                    Button("Pulse") { pulses += 1 }
                    KeyframeAnimator(initialValue: Pulse(), trigger: pulses) { value in
                        Circle().fill(Color.blue).frame(width: 36, height: 36)
                            .scaleEffect(value.scale)
                            .padding(.leading, value.offset)
                    } keyframes: { _ in
                        KeyframeTrack(\Pulse.scale) {
                            LinearKeyframe(1.6, duration: 0.18)
                            SpringKeyframe(1.0, duration: 0.5, spring: .bouncy)
                        }
                        KeyframeTrack(\Pulse.offset) {
                            CubicKeyframe(80.0, duration: 0.4)
                            CubicKeyframe(0.0, duration: 0.4)
                        }
                    }
                    .frame(height: 64, alignment: .leading)
                }
            }

            ControlExample("contentTransition rolls a number when it changes") {
                HStack(spacing: 16) {
                    Button("Add") { withAnimation(.easeOut(duration: 0.3)) { count += 1 } }
                    Button("Subtract") { withAnimation(.easeOut(duration: 0.3)) { count -= 1 } }
                    Text("\(count)").font(.title).contentTransition(.numericText()).frame(width: 60, height: 36)
                }
            }

            ControlExample("matchedGeometryEffect makes two views one view that moves") {
                VStack(alignment: .leading, spacing: 12) {
                    Button(detailShown ? "Shrink" : "Grow") { withAnimation(.easeInOut(duration: 0.5)) { detailShown.toggle() } }
                    if detailShown {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Detail").font(.caption)
                            RoundedRectangle(cornerRadius: 14).fill(Color.orange).frame(width: 240, height: 100)
                                .matchedGeometryEffect(id: "card", in: hero)
                        }
                    } else {
                        RoundedRectangle(cornerRadius: 8).fill(Color.orange).frame(width: 70, height: 40)
                            .matchedGeometryEffect(id: "card", in: hero)
                    }
                }
            }        }
    }
}

/// The value the keyframe example animates.
private struct Pulse {
    var scale = 1.0
    var offset = 0.0
}
