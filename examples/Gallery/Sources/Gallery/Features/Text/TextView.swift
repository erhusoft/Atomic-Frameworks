// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct TextView: View {
    @State private var number = "111,111.00"
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ControlExample("Typography styles") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Large title").font(.largeTitle)
                    Text("Title").font(.title)
                    Text("Section heading").font(.headline)
                    Text("Body text").font(.body)
                    Text("Caption").font(.caption).foregroundColor(.secondary)
                    Text("Monospaced text").font(.system(.body, design: .monospaced))
                    Text("Bold body text").bold()
                }
            }

            ControlExample("Emoji and text baselines") {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Emoji keep their colors: 😀 🍋 🚀 ❤️ 👍🏽")
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("Total").font(.largeTitle)
                        Text("1,234.00").font(.title)
                        Text("USD").font(.caption).foregroundColor(.secondary)
                        Button("Pay") {}
                    }
                    HStack(alignment: .lastTextBaseline, spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Two lines,").font(.title)
                            Text("aligned on the last").font(.body)
                        }
                        Text("← last baseline").font(.caption).foregroundColor(.secondary)
                    }
                    Text("مرحبا · שלום · 你好 · こんにちは · 안녕 · नमस्ते")
                }
            }

            ControlExample("Monospaced digits") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 32) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Proportional")
                            Text("111,111.00").font(.custom("Georgia", size: 24))
                            Text("888,888.00").font(.custom("Georgia", size: 24))
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Tabular digits")
                            Text("111,111.00").font(.custom("Georgia", size: 24))
                            Text("888,888.00").font(.custom("Georgia", size: 24))
                        }.monospacedDigit()
                    }
                    Text(number).monospacedDigit().font(.system(size: 24))
                    Text("Font variant: 123,456.00").font(.system(size: 20).monospacedDigit())
                    TextField("Amount", text: $number).monospacedDigit()
                    Button("Change digits") {
                        number = number == "111,111.00" ? "888,888.00" : "111,111.00"
                    }
                }
            }

            ControlExample("Wrapping and inherited style") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Text wraps to the available width. Tracking and multiline alignment are still under review.")
                        .frame(width: 320, alignment: .leading)
                    Text("A long label that ends after two lines when its width is constrained.")
                        .lineLimit(2)
                        .frame(width: 320, alignment: .leading)
                    Text("This paragraph has extra vertical space between each wrapped line.")
                        .lineSpacing(6)
                        .frame(width: 320, alignment: .leading)
                    Text("Secondary text inherits its font but uses a secondary color.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            ControlExample("truncationMode and minimumScaleFactor") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Quarterly-report-final-version-3.pdf").lineLimit(1).truncationMode(.tail)
                        .frame(width: 160, alignment: .leading)
                    Text("Quarterly-report-final-version-3.pdf").lineLimit(1).truncationMode(.middle)
                        .frame(width: 160, alignment: .leading)
                    Text("Quarterly-report-final-version-3.pdf").lineLimit(1).truncationMode(.head)
                        .frame(width: 160, alignment: .leading)
                    Text("Quarterly-report-final-version-3.pdf").lineLimit(1).minimumScaleFactor(0.6)
                        .frame(width: 160, alignment: .leading)
                }
            }
        }
    }
}
