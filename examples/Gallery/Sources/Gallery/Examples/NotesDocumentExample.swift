// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
import UniformTypeIdentifiers
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// A text document, for the `DocumentGroup` of the example app: open one with the `newDocument` action.
struct NoteFile: FileDocument {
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

/// The editor of a note: a text editor over the document, with a status line.
struct NotesEditor: View {
    let file: FileDocumentConfiguration<NoteFile>

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextEditor(text: file.$document.text)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            Text("\(file.document.text.count) characters").font(.caption).foregroundColor(.secondary)
                .padding(8)
        }
    }
}
