//
//  LSPDiagnostic.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI

// A diagnostic reported by a language server (LSP `publishDiagnostics`). Positions are 0-based
// line/character, matching the protocol.
struct LSPDiagnostic: Identifiable {
    let id = UUID()
    let line: Int
    let character: Int
    let endLine: Int
    let endCharacter: Int
    let severity: Severity
    let message: String

    enum Severity: Int {
        case error = 1, warning = 2, information = 3, hint = 4

        var color: Color {
            switch self {
            case .error: .red
            case .warning: .orange
            case .information: .blue
            case .hint: .secondary
            }
        }

        var icon: String {
            switch self {
            case .error: "xmark.octagon.fill"
            case .warning: "exclamationmark.triangle.fill"
            case .information: "info.circle.fill"
            case .hint: "lightbulb.fill"
            }
        }
    }
}
