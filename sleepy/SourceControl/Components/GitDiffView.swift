//
//  GitDiffView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI

// The comparison pane, modelled on Xcode's: a header bar with the subject + a Side-by-Side / Inline
// switch, then either a two-column before|after comparison or the classic unified diff. Drives a
// single file, a past commit, or the whole workspace ("All Changes").
struct GitDiffView: View {
    let diff: String
    var change: GitChange? = nil
    var commit: GitCommit? = nil
    var allChangesCount: Int? = nil
    @State private var mode: Mode = .sideBySide
    // Parsed once per diff (off the main actor) and cached, so view updates re-render the cached
    // rows instead of re-parsing the whole — sometimes huge — diff on every pass.
    @State private var rows: [DiffRow] = []
    @State private var inlineRows: [DiffLine] = []
    @State private var isParsing = false
    // Added / removed counts, computed once with the parse rather than on every render.
    @State private var added = 0
    @State private var removed = 0

    enum Mode: String, CaseIterable, Identifiable {
        case sideBySide = "Side by Side"
        case inline = "Inline"
        var id: String { rawValue }
    }

    private var hasContent: Bool { change != nil || commit != nil || allChangesCount != nil }

    var body: some View {
        Group {
            if hasContent {
                VStack(spacing: 0) {
                    headerBar
                    content
                }
                .padding()
            }else {
                ContentUnavailableView {
                    Label("No Change Selected", systemImage: "plusminus")
                }description: {
                    Text("Select All Changes, a file, or a commit to see what changed.")
                }
            }
        }
        .task(id: diff) {
            let text = diff
            isParsing = true
            let parsed = await Task.detached { () -> (side: [DiffRow], inline: [DiffLine], added: Int, removed: Int) in
                let inline = DiffParser.inlineLines(text)
                var added = 0, removed = 0
                for line in inline {
                    if line.kind == .addition { added += 1 }
                    else if line.kind == .deletion { removed += 1 }
                }
                return (DiffParser.sideBySide(text), inline, added, removed)
            }.value
            rows = parsed.side
            inlineRows = parsed.inline
            added = parsed.added
            removed = parsed.removed
            isParsing = false
        }
    }

    @ViewBuilder
    private var content: some View {
        if diff.isEmpty {
            Spacer()
            Text("No textual diff to show.")
                .foregroundStyle(.secondary)
            Spacer()
        }else if isParsing && rows.isEmpty {
            Spacer()
            ProgressView()
            Spacer()
        }else {
            switch mode {
            case .sideBySide: comparison
            case .inline: inline
            }
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 8) {
            headerLabel
            Spacer()
            diffStats
            Picker("", selection: $mode) {
                ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    // Added / removed line counts for the current diff, à la Xcode's change bar.
    @ViewBuilder
    private var diffStats: some View {
        if added > 0 || removed > 0 {
            HStack(spacing: 6) {
                if added > 0 { Text("+\(added)").foregroundStyle(.green) }
                if removed > 0 { Text("−\(removed)").foregroundStyle(.red) }
            }
            .font(.caption.monospacedDigit())
            .help("\(added) added, \(removed) removed")
        }
    }

    @ViewBuilder
    private var headerLabel: some View {
        if let count = allChangesCount {
            HStack(spacing: 8) {
                Image(systemName: "rectangle.stack")
                    .foregroundStyle(.tint)
                Text("All Changes")
                    .bold()
                Text("\(count) file\(count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }else if let change {
            HStack(spacing: 8) {
                Text(change.code.badge)
                    .font(.caption.monospaced())
                    .bold()
                    .foregroundStyle(change.code.color)
                Text(change.path)
                    .bold()
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(change.staged ? "Staged" : "Working Tree")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }else if let commit {
            HStack(spacing: 8) {
                Image(systemName: "clock")
                    .foregroundStyle(.secondary)
                Text(commit.hash)
                    .font(.caption.monospaced())
                    .bold()
                    .foregroundStyle(.tint)
                Text(commit.subject)
                    .bold()
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    // MARK: - Side-by-side comparison

    private var comparison: some View {
        ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                ForEach(rows) { row in
                    DiffRowView(row: row)
                }
            }
            .padding(.vertical, 4)
        }
        .scrollIndicators(.visible)
    }

    // MARK: - Inline (classic unified) diff

    private var inline: some View {
        ScrollView([.vertical, .horizontal]) {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(inlineRows) { line in
                    Text(line.text.isEmpty ? " " : line.text)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Self.color(for: line.kind))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Self.background(for: line.kind))
                }
            }
            .padding(.vertical, 8)
        }
    }

    private static func color(for kind: DiffLine.Kind) -> Color {
        switch kind {
        case .meta: .secondary
        case .hunk: .cyan
        case .addition: .green
        case .deletion: .red
        case .context: .primary
        }
    }

    private static func background(for kind: DiffLine.Kind) -> Color {
        switch kind {
        case .hunk: .cyan.opacity(0.08)
        case .addition: .green.opacity(0.10)
        case .deletion: .red.opacity(0.10)
        case .meta, .context: .clear
        }
    }
}

// One rendered row of the side-by-side comparison.
private struct DiffRowView: View {
    let row: DiffRow

    var body: some View {
        switch row.kind {
        case .fileHeader:
            HStack(spacing: 6) {
                Image(systemName: "doc.text")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(row.headerText ?? "")
                    .font(.caption.monospaced())
                    .bold()
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.07))
        case .hunk:
            Text(row.headerText ?? "")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.cyan)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 2)
                .background(.cyan.opacity(0.08))
        default:
            HStack(alignment: .top, spacing: 0) {
                cell(number: row.leftNumber, text: row.leftText, background: leftBackground)
                Rectangle()
                    .fill(.white.opacity(0.08))
                    .frame(width: 1)
                cell(number: row.rightNumber, text: row.rightText, background: rightBackground)
            }
        }
    }

    private var leftBackground: Color {
        switch row.kind {
        case .deletion, .modification: .red.opacity(0.12)
        default: .clear
        }
    }

    private var rightBackground: Color {
        switch row.kind {
        case .addition, .modification: .green.opacity(0.12)
        default: .clear
        }
    }

    private func cell(number: Int?, text: String?, background: Color) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(number.map(String.init) ?? "")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 36, alignment: .trailing)
            Text(text ?? "")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
        .padding(.vertical, 1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background)
    }
}

#Preview {
    GitDiffView(
        diff: "diff --git a/main.swift b/main.swift\n@@ -1,3 +1,3 @@\n unchanged line\n-let old = 1\n+let new = 2\n trailing",
        change: GitChange(path: "main.swift", code: .modified, staged: false)
    )
    .padding()
}
