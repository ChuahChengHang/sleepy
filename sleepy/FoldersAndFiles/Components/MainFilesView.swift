//
//  FilesView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 28/5/26.
//

import SwiftUI

struct MainFilesView: View {
    @Environment(TerminalSession.self) private var terminal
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
                    FolderView()
                )
                .overlay(alignment: .trailing) {
                    resizeEdge
                }
                .padding(.vertical)

            // The editor pane stacks the terminal drawer below it, so the terminal only ever
            // covers the code editor — never the folder pane or sidebar. A maximized terminal
            // takes over the whole editor column (the editor card hides).
            VStack(spacing: 8) {
                if !(terminal.isVisible && terminal.isMaximized) {
                    RoundedRectangle(cornerRadius: 40)
                        .fill(.ultraThinMaterial)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .glassEffect(in: RoundedRectangle(cornerRadius: 40))
                        .overlay(
                            FilesView()
                        )
                        .overlay(alignment: .leading) {
                            resizeEdge
                        }
                }

                if terminal.isVisible {
                    BottomPanel()
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.vertical)
            .animation(.smooth(duration: 0.25), value: terminal.isVisible)
            .animation(.smooth(duration: 0.25), value: terminal.isMaximized)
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
        .environment(Workspace())
}
