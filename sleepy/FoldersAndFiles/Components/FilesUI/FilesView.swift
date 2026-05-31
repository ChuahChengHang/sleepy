//
//  FilesView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 30/5/26.
//

import SwiftUI
internal import System

struct FilesView: View {
    @Binding var selectedFileURL: URL?
    @State private var isDirty: Bool = false
    var body: some View {
        if let fileURL = selectedFileURL {
            VStack {
                VStack {
                    HStack {
                        Label(fileURL.lastPathComponent, systemImage: "doc.fill")
                            .bold()
                            .italic()
                        if isDirty {
                            Circle()
                                .fill(.white)
                                .frame(width: 15, height: 15)
                        }
                    }
                    .padding(.top)
                }
                CodeEditor(fileURL: $selectedFileURL, isDirty: $isDirty)
            }
        }else {
            ContentUnavailableView {
                Label("No File Selected", systemImage: "xmark.circle")
            }description: {
                Text("Selected a File from the Workspace")
            }
        }
    }
}

#Preview {
    FilesView(selectedFileURL: .constant(URL(filePath: "")))
}
