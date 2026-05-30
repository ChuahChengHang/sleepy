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
    var body: some View {
        if let fileURL = selectedFileURL {
            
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
