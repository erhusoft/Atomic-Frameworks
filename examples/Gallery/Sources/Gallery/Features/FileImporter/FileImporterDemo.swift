// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
import UniformTypeIdentifiers
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

struct NotesFile: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    var text: String
    init(text: String) { self.text = text }
    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

struct FileImporterDemo: View {
    @State private var saving = false
    @State private var pickingOne = false
    @State private var pickingMany = false
    @State private var pickingFolder = false
    @State private var summary = "Nothing chosen yet"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ControlExample("fileImporter opens the system's open dialog") {
                HStack(spacing: 8) {
                    Button("Choose a picture") { pickingOne = true }
                    Button("Choose several files") { pickingMany = true }
                    Button("Choose a folder") { pickingFolder = true }
                }
                .fileImporter(isPresented: $pickingOne, allowedContentTypes: [.png, .jpeg]) { result in
                    summary = describe(result.map { [$0] })
                }
                .fileImporter(isPresented: $pickingMany, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
                    summary = describe(result)
                }
                .fileImporter(isPresented: $pickingFolder, allowedContentTypes: [.folder]) { result in
                    summary = describe(result.map { [$0] })
                }
                Text(summary).foregroundStyle(.secondary)
            }

            ControlExample("fileExporter saves a document where you choose") {
                Button("Save a note...") { saving = true }
                    .fileExporter(isPresented: $saving, document: NotesFile(text: "A note written from the gallery."),
                                  contentType: .plainText, defaultFilename: "Note") { result in
                        switch result {
                        case let .success(url): summary = "Saved \(url.lastPathComponent)"
                        case .failure: summary = "Not saved"
                        }
                    }
            }
        }
    }

    private func describe(_ result: Result<[URL], Error>) -> String {
        switch result {
        case let .success(urls): urls.map(\.lastPathComponent).joined(separator: ", ")
        case .failure: "Cancelled"
        }
    }
}
