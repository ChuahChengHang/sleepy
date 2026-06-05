//
//  ChangeRow.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI

struct ChangeRow: View {
    let change: GitChange
    let isSelected: Bool
    let git: GitService
    let onSelect: () -> Void
    let onDiscard: () -> Void

    // Parent directory of the change, relative to the repo (empty for root-level files).
    private var directory: String { (change.path as NSString).deletingLastPathComponent }

    var body: some View {
        Button {
            onSelect()
        }label: {
            HStack(spacing: 8) {
                Text(change.code.badge)
                    .font(.caption2.monospaced())
                    .bold()
                    .foregroundStyle(change.code.color)
                    .frame(width: 14)

                Image(systemName: "doc.text")
                    .foregroundStyle(.secondary)
                    .frame(width: 16)

                Text(change.fileName)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .fixedSize(horizontal: false, vertical: true)

                // Dimmed parent directory so two files with the same name are distinguishable
                // (VSCode-style). Truncates from the head to keep the meaningful tail visible.
                if !directory.isEmpty {
                    Text(directory)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.head)
                        .layoutPriority(-1)
                }

                Spacer(minLength: 4)

                stageButton
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(.white.opacity(0.08))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(change.path)
        .contextMenu {
            if change.staged {
                Button("Unstage") { git.unstage(change) }
            }else {
                Button("Stage") { git.stage(change) }
            }
            Divider()
            Button("Discard Changes", role: .destructive) { onDiscard() }
        }
    }

    @ViewBuilder
    private var stageButton: some View {
        if change.staged {
            iconButton("minus", help: "Unstage") { git.unstage(change) }
        }else {
            iconButton("plus", help: "Stage") { git.stage(change) }
        }
    }

    private func iconButton(_ systemName: String, help: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
        }label: {
            Image(systemName: systemName)
                .font(.caption)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .help(help)
    }
}

#Preview {
    ChangeRow(change: GitChange(path: "sleepy/ContentView.swift", code: .modified, staged: false), isSelected: true, git: GitService(), onSelect: {}, onDiscard: {})
        .padding()
}
