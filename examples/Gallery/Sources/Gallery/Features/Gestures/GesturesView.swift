// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct GesturesView: View {
    @State private var singles = 0
    @State private var doubles = 0
    @State private var triples = 0
    @State private var longs = 0
    @State private var pressing = false
    @State private var hint = "Hold, then drag"
    @State private var verdict = "Click once or twice"
    @GestureState private var drag = CGSize(width: 0, height: 0)
    @State private var offset = CGSize(width: 0, height: 0)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("onTapGesture: one, two and three clicks share the same view") {
                Text("Click, double click or triple click me")
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .background(.card).border(.cardStroke).cornerRadius(8)
                    .onTapGesture(count: 3) { triples += 1 }
                    .onTapGesture(count: 2) { doubles += 1 }
                    .onTapGesture { singles += 1 }
                Text("Singles \(singles)   Doubles \(doubles)   Triples \(triples)").foregroundStyle(.secondary)
            }

            ControlExample("DragGesture moves a view; GestureState follows the drag and comes back") {
                ZStack(alignment: .topLeading) {
                    Circle().fill(drag.width == 0 && drag.height == 0 ? Color.accent : Color.orange)
                        .frame(width: 56, height: 56)
                        .offset(x: offset.width + drag.width, y: offset.height + drag.height)
                        .gesture(DragGesture()
                            .updating($drag) { value, state, _ in state = value.translation }
                            .onEnded { value in
                                offset = CGSize(width: offset.width + value.translation.width, height: offset.height + value.translation.height)
                            })
                }
                .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                .background(.card).border(.cardStroke).cornerRadius(8)
                .clipped()
                Text("Offset \(Int(offset.width)), \(Int(offset.height))").foregroundStyle(.secondary)
            }

            ControlExample("Composed gestures: long press then drag, and double before single") {
                Text(hint)
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .background(.card).border(.cardStroke).cornerRadius(8)
                    .gesture(LongPressGesture(minimumDuration: 0.4).sequenced(before: DragGesture())
                        .onChanged { value in
                            switch value {
                            case .first: hint = "Keep holding..."
                            case .second(_, nil): hint = "Picked up: drag now"
                            case let .second(_, drag?): hint = "Dragging \(Int(drag.translation.width)), \(Int(drag.translation.height))"
                            }
                        }
                        .onEnded { _ in hint = "Dropped" })
                Text(verdict)
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .background(.card).border(.cardStroke).cornerRadius(8)
                    .gesture(TapGesture(count: 2).exclusively(before: TapGesture())
                        .onEnded { value in
                            switch value {
                            case .first: verdict = "Double click"
                            case .second: verdict = "Single click"
                            }
                        })
            }

            ControlExample("onLongPressGesture runs when the time is up") {
                Text(pressing ? "Keep holding..." : "Hold me for half a second")
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .background(pressing ? Color.accent : Color.card).cornerRadius(8)
                    .foregroundColor(pressing ? .white : .primary)
                    .onLongPressGesture(perform: { longs += 1 }, onPressingChanged: { pressing = $0 })
                Text("Long presses \(longs)").foregroundStyle(.secondary)
            }
        }
    }
}
