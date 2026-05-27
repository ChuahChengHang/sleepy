//
//  EditorView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 27/5/26.
//

import SwiftUI
internal import System

struct EditorView: View {
    @State private var folderURL: URL?
    @State private var files: [URL] = []
    @State private var errorGettingFiles: Bool = false
    var body: some View {
        VStack {
            Text("hi")
        }
    }
}

#Preview {
    EditorView()
}
