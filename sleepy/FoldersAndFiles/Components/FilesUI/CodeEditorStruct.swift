//
//  CodeEditorStruct.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 30/5/26.
//

import SwiftUI
import Observation

@MainActor
@Observable
final class EditorDocument: Identifiable {
    let fileURL: URL
    var text: String = "" { didSet { textChanged() } }
    var isDirty: Bool = false
    var loadError: String?

    private var savedText = ""
    private var autosave: Task<Void, Never>?

    // The file URL is a stable identity for tabs and editor state. `nonisolated` so the
    // Identifiable conformance doesn't cross the main actor (fileURL is an immutable let).
    nonisolated var id: URL { fileURL }
    var displayName: String { fileURL.lastPathComponent }

    // Detected from the extension/name, with the first line as a shebang fallback.
    var language: Language {
        let firstLine = text.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init)
        return Language.detect(for: fileURL, firstLine: firstLine)
    }

    init(fileURL: URL) {
        self.fileURL = fileURL
        load()
    }

    var fileKind: FileKind { FileKind.of(fileURL) }

    private func load() {
        guard fileKind == .text else { return } // images/binaries get a preview, not a text load.
        do {
            let contents = try String(contentsOf: fileURL, encoding: .utf8)
            savedText = contents
            text = contents
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func textChanged() {
        isDirty = (text != savedText)
        autosave?.cancel()
        guard isDirty else { return }
        autosave = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.save()
        }
    }

    func save() {
        guard isDirty else { return }
        do {
            try text.write(to: fileURL, atomically: true, encoding: .utf8)
            savedText = text
            isDirty = false
        } catch {
            loadError = "Save failed: \(error.localizedDescription)"
        }
    }

    func flush() {
        autosave?.cancel()
        save()
    }
}
