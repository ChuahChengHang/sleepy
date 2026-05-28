//
//  FilesView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 28/5/26.
//

import SwiftUI

struct MainFilesView: View {
    @State private var selectedFolderURL: URL?
    @State private var selectedFileURL: URL?
    var body: some View {
        HStack {
            RoundedRectangle(cornerRadius: 40)
                .fill(.ultraThinMaterial)
                .frame(width: 300, height: 810)
                .glassEffect(in: RoundedRectangle(cornerRadius: 40))
                .overlay(
                    FolderView(selectedFolderURL: $selectedFolderURL)
                )
            RoundedRectangle(cornerRadius: 40)
                .fill(.ultraThinMaterial)
                .frame(maxWidth: .infinity, maxHeight: 810)
                .glassEffect(in: RoundedRectangle(cornerRadius: 40))
                .overlay(
                    FilesView(selectedFileURL: $selectedFileURL)
                )
            Spacer()
        }
        .onAppear {
            
        }
    }
}

#Preview {
    MainFilesView()
}
