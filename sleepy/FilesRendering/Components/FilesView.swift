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
            ContentUnavailableView {
                Label("No File Selected", systemImage: "xmark.circle")
            }description: {
                Text("Select a File to Start")
            }
        }
    }
}

#Preview {
    FilesView(selectedFileURL: .constant(URL(filePath: "")))
}
