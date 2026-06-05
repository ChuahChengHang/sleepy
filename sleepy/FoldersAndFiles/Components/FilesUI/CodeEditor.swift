//
//  CodeEditor.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 31/5/26.
//

import SwiftUI

struct CodeEditor: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LanguageService.self) private var lsp
    @Environment(Workspace.self) private var workspace
    @Bindable var document: EditorDocument

    // The reveal request only applies to this editor if it targets this document.
    private var revealForThisDocument: Workspace.RevealTarget? {
        guard let target = workspace.revealTarget, target.documentID == document.id else { return nil }
        return target
    }

    var body: some View {
        Group {
            if let error = document.loadError {
                ContentUnavailableView {
                    Label("Couldn't Open File", systemImage: "exclamationmark.triangle")
                }description: {
                    Text(error)
                }
            }else {
                CodeEditorView(
                    text: $document.text,
                    language: document.language,
                    theme: settings.theme,
                    font: settings.editorFont,
                    softWrap: settings.softWrap,
                    diagnostics: lsp.diagnostics(for: document.fileURL),
                    diagnosticsToken: lsp.token,
                    revealLine: revealForThisDocument?.line,
                    revealToken: revealForThisDocument?.token ?? 0,
                    goToDefinition: { line, character in
                        // ⌘-click → resolve the definition, then open it at its line.
                        lsp.definition(for: document.fileURL, language: document.language, line: line, character: character) { target in
                            if let target { workspace.open(target.url, line: target.line + 1) }
                        }
                    }
                )
                .padding()
            }
        }
        .task(id: document.id) {
            lsp.didOpen(document)
        }
        .onChange(of: document.text) {
            lsp.didChange(document)
        }
        .background {
            Button {
                document.flush() // flush is cancelling autosave and saving the file.
            }label: {
                EmptyView()
            }
            .keyboardShortcut("s", modifiers: .command)
            .opacity(0)
        }
    }
}

#Preview {
    CodeEditor(document: EditorDocument(fileURL: URL(filePath: "/etc/hosts")))
        .environment(AppSettings())
}
