//
//  ProblemsPanel.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 2/6/26.
//

import SwiftUI

// The Problems tab of the bottom panel: every file with diagnostics (language server + the last
// project build), grouped by file, Xcode/VSCode-style. Rows jump to the offending line. Lives in
// the dark drawer next to the terminal, so it styles for a dark background.
struct ProblemsPanel: View {
    @Environment(LanguageService.self) private var lsp
    @Environment(Workspace.self) private var workspace

    private struct FileGroup: Identifiable {
        let url: URL
        let diagnostics: [LSPDiagnostic]
        var id: URL { url }
    }

    var body: some View {
        let groups = fileGroups
        if groups.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "checkmark.circle")
                    .font(.title2)
                    .foregroundStyle(.green)
                Text("No problems detected")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(groups) { group in
                        fileHeader(group)
                        ForEach(group.diagnostics) { diagnostic in
                            row(diagnostic, in: group.url)
                        }
                    }
                }
                .padding(.vertical, 6)
            }
            .scrollIndicators(.visible)
        }
    }

    private var fileGroups: [FileGroup] {
        lsp.allDiagnostics
            .map { FileGroup(url: $0.key, diagnostics: $0.value.sorted { $0.line < $1.line }) }
            .sorted { $0.url.lastPathComponent.localizedCaseInsensitiveCompare($1.url.lastPathComponent) == .orderedAscending }
    }

    private func fileHeader(_ group: FileGroup) -> some View {
        HStack(spacing: 6) {
            FileIconView(url: group.url, size: 13)
            Text(group.url.lastPathComponent)
                .font(.caption)
                .bold()
                .foregroundStyle(.white.opacity(0.9))
            Text("\(group.diagnostics.count)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(.white.opacity(0.05))
    }

    private func row(_ diagnostic: LSPDiagnostic, in url: URL) -> some View {
        Button {
            workspace.open(url, line: diagnostic.line + 1)
        }label: {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: diagnostic.severity.icon)
                    .font(.caption2)
                    .foregroundStyle(diagnostic.severity.color)
                Text(diagnostic.message)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)
                Spacer(minLength: 6)
                Text("Ln \(diagnostic.line + 1)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }
            .padding(.leading, 26)
            .padding(.trailing, 12)
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ProblemsPanel()
        .environment(LanguageService())
        .environment(Workspace())
        .frame(width: 480, height: 260)
        .background(.black)
}
