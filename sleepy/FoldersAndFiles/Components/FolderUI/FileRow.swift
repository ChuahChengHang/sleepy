//
//  FileRow.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 29/5/26.
//

import SwiftUI

struct FileRow: View {
    @Bindable var node: FileNode
    @Binding var selectedFileURL: URL?
    let indent: CGFloat
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Button {
                handleTap()
            }label: {
                HStack(spacing: 6) {
                    Group {
                        if node.isDirectory {
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .rotationEffect(.degrees(node.isExpanded ? 90 : 0))
                        }
                    }
                    .frame(width: 12)
                    
                    Image(systemName: node.isDirectory ? "folder.fill" : "doc.text")
                        .foregroundStyle(node.isDirectory ? Color.accentColor : .secondary)
                        .frame(width: 18)
                    
                    Text(node.url.lastPathComponent)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 5)
                .padding(.horizontal, 8)
                .padding(.leading, indent)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            
            if node.isExpanded {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(node.children ?? []) { child in
                        FileRow(node: child, selectedFileURL: $selectedFileURL, indent: indent + 16)
                    }
                }
                .transition(.opacity)
            }
        }
    }
    
    private func handleTap() {
        if node.isDirectory {
            if !node.isLoaded { node.loadChildren() }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                node.isExpanded.toggle()
            }
        } else {
            selectedFileURL = node.url
            print("File Opening!")
        }
    }
}
