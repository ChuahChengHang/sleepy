//
//  FilesView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 28/5/26.
//

import SwiftUI
internal import System

struct FilesView: View {
    @Binding var selectedFileURL: URL?
    var body: some View {
        VStack {
            if let fileURL = selectedFileURL {
                Text(fileURL.lastPathComponent)
            }else {
                ContentUnavailableView {
                    Label("No File Selected", systemImage: "xmark.circle")
                }description: {
                    Text("Select a File From your Workspace to start")
                }
            }
        }
    }
}

#Preview {
    FilesView(selectedFileURL: .constant(URL(filePath: "")))
}
