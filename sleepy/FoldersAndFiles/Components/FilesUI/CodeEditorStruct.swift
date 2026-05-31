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
final class EditorDocument {
    let fileURL: URL
    var text: String = "" { didSet { textChanged() } }
    var isDirty: Bool = false
    var loadError: String?

    private var savedText = ""
    private var autosave: Task<Void, Never>?

    init(fileURL: URL) {
        self.fileURL = fileURL
        load()
    }

    private func load() {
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
