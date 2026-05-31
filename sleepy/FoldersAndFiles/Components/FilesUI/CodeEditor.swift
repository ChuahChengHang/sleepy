//
//  CodeEditor.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 31/5/26.
//

import SwiftUI
internal import System

struct CodeEditor: View {
    @Binding var fileURL: URL?
    @State private var text: String = ""
    @State private var loadError: String?
    @State private var document: EditorDocument?
    @Binding var isDirty: Bool
    var body: some View {
        Group {
            if let document {
                if let error = document.loadError {
                    ContentUnavailableView {
                        Label("Couldn't Open File", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(error)
                    }
                } else {
                    EditorContainer(document: document)
                        .padding()
                }
            } else {
                ContentUnavailableView {
                    Label("No File", systemImage: "doc")
                }
            }
        }
        .task(id: fileURL) {
            document?.flush()
            document = fileURL.map { EditorDocument(fileURL: $0) }
        }
        .onChange(of: document?.isDirty ?? false) { _, dirty in
            withAnimation {
                isDirty = dirty
            }
        }
        .background {
            Button {
                document?.flush()
            } label: {
                EmptyView()
            }
                .keyboardShortcut("s", modifiers: .command)
                .opacity(0)
        }
    }
}

private struct EditorContainer: View {
    @Bindable var document: EditorDocument
    var body: some View {
        CodeEditorView(text: $document.text)
    }
}

#Preview {
    CodeEditor(fileURL: .constant(URL(filePath: "")), isDirty: .constant(false))
}
