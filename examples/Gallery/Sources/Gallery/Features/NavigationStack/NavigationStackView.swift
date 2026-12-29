// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

private struct Album: Hashable {
    let title: String
    let artist: String
    let tracks: [String]
}

private struct NavigationDemoPage: Hashable {
    let message: String
}

private let albums = [
    Album(title: "Blue Hour", artist: "Mara Velez", tracks: ["Low light", "Harbor", "After rain"]),
    Album(title: "Static Bloom", artist: "The Quiet Engines", tracks: ["Warm up", "Glass", "Overtone", "Afterglow"]),
    Album(title: "Field Notes", artist: "Iris Kade", tracks: ["North", "Ridge"]),
]

/// A NavigationStack with values: each album pushes its page, whose tracks push a third.
struct NavigationStackView: View {
    @State private var path = NavigationPath()
    @State private var isHelpPresented = false
    @State private var isSettingsPresented = false
    @State private var selectedDemoPage: NavigationDemoPage?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("NavigationStack pushes a view and a back button brings it back") {
                NavigationStack(path: $path) {
                    List {
                        ForEach(albums, id: \.title) { album in
                            NavigationLink(album.title, value: album)
                        }
                        NavigationLink("About this example") {
                            Text("Written with NavigationLink and an inline destination.")
                        }
                        Button("Help (from a binding)") { isHelpPresented = true }
                    }
                    .navigationTitle("Albums")
                    .navigationDestination(for: Album.self) { album in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(album.title).font(.system(size: 17, weight: .semibold))
                            Text(album.artist).foregroundColor(.secondary)
                            ForEach(album.tracks, id: \.self) { track in
                                NavigationLink(track, value: track)
                            }
                        }
                        .padding(12)
                        .navigationTitle(album.title)
                    }
                    .navigationDestination(for: String.self) { track in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(track).font(.system(size: 17, weight: .semibold))
                            Text("Now playing").foregroundColor(.secondary)
                            Button("Pop to the albums") { path = NavigationPath() }
                        }
                        .padding(12)
                        .navigationTitle(track)
                    }
                    .navigationDestination(isPresented: $isHelpPresented) {
                        Text("This page is controlled by a binding.")
                            .navigationTitle("Help")
                    }
                    .navigationDestination(isPresented: $isSettingsPresented) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Presented from a binding without a NavigationLink.")
                            Button("Close settings") { isSettingsPresented = false }
                        }
                        .padding(12)
                        .navigationTitle("Settings")
                    }
                    .navigationDestination(item: $selectedDemoPage) { page in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(page.message)
                            Button("Clear selected page") { selectedDemoPage = nil }
                        }
                        .padding(12)
                        .navigationTitle("Item destination")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading).frame(height: 220, alignment: .topLeading)
            }
            ControlExample("The path is yours: \(path.count) pushed") {
                HStack(spacing: 8) {
                    Button("Pop one") { if !path.isEmpty { path.removeLast() } }
                    Button("Pop all") { path = NavigationPath() }
                    Button("Show help") { isHelpPresented = true }
                    Button("Show settings") { isSettingsPresented = true }
                    Button("Show item") {
                        selectedDemoPage = NavigationDemoPage(message: "Presented from an optional hashable item.")
                    }
                }
            }
        }
    }
}
