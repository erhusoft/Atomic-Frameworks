// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct ImageView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("An Image that fits whole in its box") {
                Image(nsImage: SamplePicture.large)
                    .resizable().scaledToFit()
                    .frame(width: 320, height: 160)
                    .background(.cardSecondary)
            }

            ControlExample("Four ways to fill a 120 by 80 box") {
                HStack(spacing: 12) {
                    labelled("original size") { Image(nsImage: SamplePicture.large) }
                    labelled("resizable") { Image(nsImage: SamplePicture.large).resizable() }
                    labelled("scaledToFit") { Image(nsImage: SamplePicture.large).resizable().scaledToFit() }
                    labelled("scaledToFill") { Image(nsImage: SamplePicture.large).resizable().scaledToFill() }
                }
            }

            ControlExample("Resizable images in a 120 by 80 frame") {
                HStack(spacing: 12) {
                    resizableExample("fit", contentMode: .fit)
                    resizableExample("fill", contentMode: .fill)
                }
            }

            ControlExample("Explicit 1:1 aspect ratio") {
                HStack(spacing: 12) {
                    ratioExample("fit", contentMode: .fit)
                    ratioExample("fill", contentMode: .fill)
                }
            }

            ControlExample("Resizable cap insets: stretch and tile the center") {
                HStack(spacing: 12) {
                    capInsetExample("stretch", mode: .stretch)
                    capInsetExample("tile", mode: .tile)
                }
            }

            ControlExample("Image interpolation") {
                HStack(spacing: 12) {
                    interpolationExample("none", mode: .none)
                    interpolationExample("low", mode: .low)
                    interpolationExample("medium", mode: .medium)
                    interpolationExample("high", mode: .high)
                }
            }

            ControlExample("Image antialiasing") {
                HStack(spacing: 12) {
                    antialiasingExample("enabled", enabled: true)
                    antialiasingExample("disabled", enabled: false)
                }
            }
        }
    }

    private func resizableExample(_ title: String, contentMode: ContentMode) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(nsImage: SamplePicture.large)
                .resizable()
                .aspectRatio(contentMode: contentMode)
                .frame(width: 120, height: 80)
                .clipped()
            Text(title).font(.caption).foregroundColor(.secondary)
        }
    }

    private func labelled(_ name: String, @ViewBuilder image: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            image().frame(width: 120, height: 80).clipped()
            Text(name).font(.caption).foregroundColor(.secondary)
        }
    }

    private func interpolationExample(_ title: String, mode: Image.Interpolation) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(nsImage: SamplePicture.small).resizable().interpolation(mode).frame(width: 120, height: 80)
            Text(title).font(.caption).foregroundColor(.secondary)
        }
    }

    private func antialiasingExample(_ title: String, enabled: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(nsImage: SamplePicture.large).resizable().antialiased(enabled)
                .frame(width: 104, height: 64).rotationEffect(.degrees(6)).frame(width: 120, height: 80)
            Text(title).font(.caption).foregroundColor(.secondary)
        }
    }

    private func ratioExample(_ title: String, contentMode: ContentMode) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(nsImage: SamplePicture.large)
                .resizable()
                .aspectRatio(1, contentMode: contentMode)
                .frame(width: 120, height: 80)
                .clipped()
            Text(title).font(.caption).foregroundColor(.secondary)
        }
    }

    private func capInsetExample(_ title: String, mode: Image.ResizingMode) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(nsImage: SamplePicture.large)
                .resizable(capInsets: EdgeInsets(top: 24, leading: 24, bottom: 24, trailing: 24), resizingMode: mode)
                .frame(width: 230, height: 100)
            Text(title).font(.caption).foregroundColor(.secondary)
        }
    }
}
