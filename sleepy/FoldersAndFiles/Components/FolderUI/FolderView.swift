//
//  FolderView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 28/5/26.
//

import SwiftUI

struct FolderView: View {
    @Environment(Workspace.self) private var workspace
    @State private var workspaceFiles = FileExplorer()
    var body: some View {
        VStack {
            if let folderURL = workspace.folderURL {
                VStack(spacing: 8) {
                    Button {
                        workspace.chooseFolder()
                    }label: {
                        Text("Workspace: \(folderURL.lastPathComponent)")
                            .bold()
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .glassEffect(in: RoundedRectangle(cornerRadius: 40))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    ScrollView {
                        GlassEffectContainer(spacing: 8) {
                            LazyVStack(alignment: .leading, spacing: 5) {
                                ForEach(workspaceFiles.rootNodes) { node in
                                    FileRow(node: node, explorer: workspaceFiles, indent: 0)
                                        .glassEffect(in: RoundedRectangle(cornerRadius: 20))
                                        .transition(.asymmetric(insertion: .opacity, removal: .identity))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .scrollIndicators(.hidden)
                    Spacer()
                }
                .padding(8)
                .onAppear {
                    withAnimation(.smooth(duration: 0.35)) {
                        workspaceFiles.loadProject(at: folderURL)
                    }
                }
                .onChange(of: workspace.folderURL) {
                    guard let folderURL = workspace.folderURL else { return }
                    withAnimation(.smooth(duration: 0.35)) {
                        workspaceFiles.loadProject(at: folderURL)
                    }
                }
            }else {
                ContentUnavailableView {
                    Label("No Workspace", systemImage: "xmark.circle")
                }description: {
                    Button {
                        workspace.chooseFolder()
                    }label: {
                        Text("Select a Workspace")
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                }
            }
        }
    }
}

#Preview {
    FolderView()
        .environment(Workspace())
}
