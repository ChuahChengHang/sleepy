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

    @State private var folderWidth: CGFloat = 300
    @State private var dragStartWidth: CGFloat?

    private let minFolderWidth: CGFloat = 200
    private let maxFolderWidth: CGFloat = 600

    var body: some View {
        HStack {
            RoundedRectangle(cornerRadius: 40)
                .fill(.ultraThinMaterial)
                .frame(maxWidth: folderWidth, maxHeight: .infinity)
                .glassEffect(in: RoundedRectangle(cornerRadius: 40))
                .overlay(
                    FolderView(selectedFolderURL: $selectedFolderURL, selectedFileURL: $selectedFileURL)
                )
                .overlay(alignment: .trailing) {
                    resizeEdge
                }
                .padding(.vertical)

            RoundedRectangle(cornerRadius: 40)
                .fill(.ultraThinMaterial)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .glassEffect(in: RoundedRectangle(cornerRadius: 40))
                .overlay(
                    FilesView(selectedFileURL: $selectedFileURL)
                )
                .overlay(alignment: .leading) {
                    resizeEdge
                }
                .padding(.vertical)
        }
        .onAppear {

        }
    }

    private var resizeEdge: some View {
        Color.clear
            .frame(width: 16)
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { value in
                        let start = dragStartWidth ?? folderWidth
                        if dragStartWidth == nil { dragStartWidth = folderWidth }
                        let proposed = (start + value.translation.width).rounded()
                        folderWidth = min(max(proposed, minFolderWidth), maxFolderWidth)
                    }
                    .onEnded { _ in
                        dragStartWidth = nil
                    }
            )
            #if os(macOS)
            .onHover { hovering in
                if hovering {
                    NSCursor.resizeLeftRight.push()
                } else {
                    NSCursor.pop()
                }
            }
            #endif
    }
}

#Preview {
    MainFilesView()
}
