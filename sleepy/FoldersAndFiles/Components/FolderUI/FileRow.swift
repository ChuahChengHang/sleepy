//
//  FileRow.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 29/5/26.
//

import SwiftUI

struct FileRow: View {
    @Environment(Workspace.self) private var workspace
    @Bindable var node: FileNode
    let explorer: FileExplorer
    let indent: CGFloat

    @State private var dialog: Dialog?
    @State private var nameInput = ""
    @State private var confirmDelete = false
    @State private var isHovering = false
    @State private var isRenaming = false
    @State private var renameText = ""
    @FocusState private var renameFocused: Bool

    private enum Dialog: Int, Identifiable {
        case newFile, newFolder
        var id: Int { rawValue }
    }

    // The row is highlighted when it's the file currently open in the editor.
    private var isSelected: Bool {
        !node.isDirectory && workspace.activeDocument?.fileURL == node.url
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            row
                .background(rowBackground)
                .contentShape(Rectangle())
                // Single-click fires immediately (no double-click delay); a double-click renames.
                .onTapGesture { if !isRenaming { handleTap() } }
                .simultaneousGesture(
                    TapGesture(count: 2).onEnded { if !isRenaming { beginRename() } }
                )
                .onHover { isHovering = $0 }
                .animation(.smooth(duration: 0.15), value: isHovering)
                .animation(.smooth(duration: 0.2), value: isSelected)
                .contextMenu { contextMenu }

            if node.isExpanded {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(node.children ?? []) { child in
                        FileRow(node: child, explorer: explorer, indent: indent + 16)
                    }
                }
                .transition(.opacity)
            }
        }
        .alert(dialogTitle, isPresented: dialogPresented) {
            TextField("Name", text: $nameInput)
            Button("Create") { performDialog() }
            Button("Cancel", role: .cancel) { dialog = nil }
        }
        .confirmationDialog("Move “\(node.url.lastPathComponent)” to Trash?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Move to Trash", role: .destructive) { explorer.delete(node.url) }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var row: some View {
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

            Group {
                if node.isDirectory {
                    Image(systemName: "folder.fill")
                        .foregroundStyle(Color.accentColor)
                }else {
                    FileIconView(url: node.url, size: 16)
                }
            }
            .frame(width: 18)

            if isRenaming {
                TextField("Name", text: $renameText)
                    .textFieldStyle(.plain)
                    .focused($renameFocused)
                    .onSubmit { commitRename() }
                    .onExitCommand { cancelRename() }
                    .onChange(of: renameFocused) { _, focused in
                        if !focused { commitRename() } // commit when focus leaves the field.
                    }
            }else {
                Text(node.url.lastPathComponent)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(isSelected ? Color.primary : .primary)
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 8)
        .padding(.leading, indent)
    }

    // One shape whose fill animates between clear / hover / selected (a switch between separate
    // views would pop instead of cross-fading), with a leading accent bar on the open file.
    private var rowBackground: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(isSelected ? Color.accentColor.opacity(0.28) : (isHovering ? Color.white.opacity(0.07) : Color.clear))
            .overlay(alignment: .leading) {
                if isSelected {
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: 3)
                        .padding(.vertical, 4)
                        .transition(.opacity.combined(with: .move(edge: .leading)))
                }
            }
    }

    @ViewBuilder
    private var contextMenu: some View {
        if node.isDirectory {
            Button("New File") { nameInput = ""; dialog = .newFile }
            Button("New Folder") { nameInput = ""; dialog = .newFolder }
            Divider()
        }
        Button("Rename") { beginRename() }
        Button("Reveal in Finder") { explorer.reveal(node.url) }
        Button("Copy Path") { copyPath() }
        Divider()
        Button("Delete", role: .destructive) { confirmDelete = true }
    }

    private var dialogTitle: String {
        switch dialog {
        case .newFile: "New File"
        case .newFolder: "New Folder"
        case .none: ""
        }
    }

    private var dialogPresented: Binding<Bool> {
        Binding(get: { dialog != nil }, set: { if !$0 { dialog = nil } })
    }

    private var targetDirectory: URL {
        node.isDirectory ? node.url : node.url.deletingLastPathComponent()
    }

    private func performDialog() {
        let name = nameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        defer { dialog = nil; nameInput = "" }
        guard !name.isEmpty else { return }
        switch dialog {
        case .newFile: explorer.createFile(named: name, in: targetDirectory)
        case .newFolder: explorer.createFolder(named: name, in: targetDirectory)
        case .none: break
        }
    }

    // MARK: - Inline rename (double-click the name)

    private func beginRename() {
        renameText = node.url.lastPathComponent
        isRenaming = true
        DispatchQueue.main.async { renameFocused = true } // wait for the field to mount.
    }

    private func commitRename() {
        guard isRenaming else { return }
        let name = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        isRenaming = false
        guard !name.isEmpty, name != node.url.lastPathComponent else { return }
        explorer.rename(node.url, to: name)
    }

    private func cancelRename() {
        isRenaming = false
    }

    private func copyPath() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(node.url.path, forType: .string)
    }

    private func handleTap() {
        if node.isDirectory {
            if !node.isLoaded { node.loadChildren() }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                node.isExpanded.toggle()
            }
        } else {
            workspace.open(node.url)
        }
    }
}

#Preview {
    FileRow(node: FileNode(url: URL(filePath: "/etc/hosts"), isDirectory: false), explorer: FileExplorer(), indent: 0)
        .environment(Workspace())
}
