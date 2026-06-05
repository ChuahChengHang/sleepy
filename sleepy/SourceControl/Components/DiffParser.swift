//
//  DiffParser.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 2/6/26.
//

import Foundation

// One rendered line of a side-by-side diff. A row holds the old (left) and new (right) sides so
// the view can lay them out in two aligned columns, Xcode-comparison style.
nonisolated struct DiffRow: Identifiable {
    enum Kind { case fileHeader, hunk, context, addition, deletion, modification }
    // Positional id (assigned by the parser). Stable across re-parses of the same diff so the
    // SwiftUI `ForEach` can reuse rows instead of rebuilding every one — unlike a fresh UUID,
    // which forced a full re-render on every view update.
    var id = 0
    let kind: Kind
    var leftNumber: Int? = nil
    var rightNumber: Int? = nil
    var leftText: String? = nil
    var rightText: String? = nil
    var headerText: String? = nil // for fileHeader / hunk rows
}

// One line of the classic inline (unified) diff. The view maps `kind` to colours; keeping the
// parse colour-free lets it run off the main actor.
nonisolated struct DiffLine: Identifiable {
    enum Kind { case meta, hunk, addition, deletion, context }
    let id: Int
    let text: String
    let kind: Kind
}

// Turns a unified `git diff` (one file or a whole-workspace combined diff) into side-by-side rows.
// Deletions are paired with the additions that follow them so a changed line shows old-on-left,
// new-on-right; unpaired removals/additions render on one side only. `nonisolated` so the (often
// large) parse can run off the main actor instead of blocking rendering.
nonisolated enum DiffParser {
    static func sideBySide(_ unified: String) -> [DiffRow] {
        var rows: [DiffRow] = []
        var oldLine = 0
        var newLine = 0
        var pendingDeletions: [(Int, String)] = []
        var pendingAdditions: [(Int, String)] = []

        func flush() {
            let count = max(pendingDeletions.count, pendingAdditions.count)
            for i in 0..<count {
                let deletion = i < pendingDeletions.count ? pendingDeletions[i] : nil
                let addition = i < pendingAdditions.count ? pendingAdditions[i] : nil
                if let deletion, let addition {
                    rows.append(DiffRow(kind: .modification, leftNumber: deletion.0, rightNumber: addition.0, leftText: deletion.1, rightText: addition.1))
                }else if let deletion {
                    rows.append(DiffRow(kind: .deletion, leftNumber: deletion.0, leftText: deletion.1))
                }else if let addition {
                    rows.append(DiffRow(kind: .addition, rightNumber: addition.0, rightText: addition.1))
                }
            }
            pendingDeletions.removeAll()
            pendingAdditions.removeAll()
        }

        for rawLine in unified.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine)
            if line.isEmpty { continue }

            if line.hasPrefix("diff --git") {
                flush()
                rows.append(DiffRow(kind: .fileHeader, headerText: path(fromDiffGit: line)))
                continue
            }
            // Metadata lines we don't render.
            if line.hasPrefix("index ") || line.hasPrefix("--- ") || line.hasPrefix("+++ ")
                || line.hasPrefix("new file") || line.hasPrefix("deleted file")
                || line.hasPrefix("similarity") || line.hasPrefix("rename ")
                || line.hasPrefix("old mode") || line.hasPrefix("new mode") {
                continue
            }
            if line.hasPrefix("Binary ") {
                rows.append(DiffRow(kind: .hunk, headerText: line))
                continue
            }
            if line.hasPrefix("@@") {
                flush()
                let starts = hunkStarts(line)
                oldLine = starts.old
                newLine = starts.new
                rows.append(DiffRow(kind: .hunk, headerText: line))
                continue
            }
            if line.hasPrefix("+") {
                pendingAdditions.append((newLine, String(line.dropFirst())))
                newLine += 1
                continue
            }
            if line.hasPrefix("-") {
                pendingDeletions.append((oldLine, String(line.dropFirst())))
                oldLine += 1
                continue
            }
            if line.hasPrefix("\\") { continue } // "\ No newline at end of file"

            // Context line (a leading space, or a bare line inside a hunk).
            flush()
            let text = line.hasPrefix(" ") ? String(line.dropFirst()) : line
            rows.append(DiffRow(kind: .context, leftNumber: oldLine, rightNumber: newLine, leftText: text, rightText: text))
            oldLine += 1
            newLine += 1
        }
        flush()
        for index in rows.indices { rows[index].id = index }
        return rows
    }

    // The classic unified diff as positionally-identified lines, classified for colouring.
    static func inlineLines(_ unified: String) -> [DiffLine] {
        unified.split(separator: "\n", omittingEmptySubsequences: false).enumerated().map { index, raw in
            let text = String(raw)
            let kind: DiffLine.Kind
            if text.hasPrefix("+++") || text.hasPrefix("---") {
                kind = .meta
            }else if text.hasPrefix("@@") {
                kind = .hunk
            }else if text.hasPrefix("+") {
                kind = .addition
            }else if text.hasPrefix("-") {
                kind = .deletion
            }else if text.hasPrefix("diff ") || text.hasPrefix("index ") {
                kind = .meta
            }else {
                kind = .context
            }
            return DiffLine(id: index, text: text, kind: kind)
        }
    }

    // "diff --git a/<old> b/<new>" -> "<new>"
    private static func path(fromDiffGit line: String) -> String {
        if let range = line.range(of: " b/") {
            return String(line[range.upperBound...])
        }
        return line.replacingOccurrences(of: "diff --git ", with: "")
    }

    // "@@ -12,7 +14,9 @@" -> (old: 12, new: 14)
    private static func hunkStarts(_ line: String) -> (old: Int, new: Int) {
        var old = 0
        var new = 0
        for part in line.split(separator: " ") {
            if part.hasPrefix("-") { old = Int(part.dropFirst().split(separator: ",").first ?? "") ?? 0 }
            if part.hasPrefix("+") { new = Int(part.dropFirst().split(separator: ",").first ?? "") ?? 0 }
        }
        return (old, new)
    }
}
