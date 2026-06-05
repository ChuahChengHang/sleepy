//
//  Theme.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI
import AppKit

// The kinds of tokens a highlighter can emit. The theme maps each to a color; tree-sitter
// capture names (e.g. "keyword.function") collapse onto these.
enum TokenType: String {
    case plain, keyword, string, comment, number, type, function, property
    case variable, constant, `operator`, punctuation, attribute
}

// A color scheme for the editor. Colors are stored as NSColor (the highlighter writes them onto
// NSTextStorage) with SwiftUI accessors for chrome and swatches.
struct Theme: Identifiable, Equatable {
    let id: String
    let name: String
    let isDark: Bool

    let backgroundColor: NSColor
    let foregroundColor: NSColor
    let currentLineColor: NSColor
    let gutterColor: NSColor
    let selectionColor: NSColor

    private let tokenColors: [TokenType: NSColor]

    func nsColor(for token: TokenType) -> NSColor {
        tokenColors[token] ?? foregroundColor
    }

    // SwiftUI accessors for chrome / preview swatches.
    var background: Color { Color(nsColor: backgroundColor) }
    var foreground: Color { Color(nsColor: foregroundColor) }
    func color(for token: TokenType) -> Color { Color(nsColor: nsColor(for: token)) }

    static func == (lhs: Theme, rhs: Theme) -> Bool { lhs.id == rhs.id }

    static func theme(id: String) -> Theme {
        all.first { $0.id == id } ?? midnight
    }

    static let all: [Theme] = [midnight, solar, mono]

    // MARK: - Built-ins

    static let midnight = Theme(
        id: "midnight",
        name: "Midnight",
        isDark: true,
        backgroundColor: NSColor(hex: 0x1A1B26),
        foregroundColor: NSColor(hex: 0xC0CAF5),
        currentLineColor: NSColor.white.withAlphaComponent(0.06),
        gutterColor: NSColor(hex: 0x565F89),
        selectionColor: NSColor(hex: 0x2E3C64),
        tokenColors: [
            .keyword: NSColor(hex: 0xBB9AF7),
            .string: NSColor(hex: 0x9ECE6A),
            .comment: NSColor(hex: 0x565F89),
            .number: NSColor(hex: 0xFF9E64),
            .type: NSColor(hex: 0x2AC3DE),
            .function: NSColor(hex: 0x7AA2F7),
            .property: NSColor(hex: 0x73DACA),
            .variable: NSColor(hex: 0xC0CAF5),
            .constant: NSColor(hex: 0xFF9E64),
            .operator: NSColor(hex: 0x89DDFF),
            .punctuation: NSColor(hex: 0x9AA5CE),
            .attribute: NSColor(hex: 0xE0AF68),
        ]
    )

    static let solar = Theme(
        id: "solar",
        name: "Solar",
        isDark: false,
        backgroundColor: NSColor(hex: 0xFDF6E3),
        foregroundColor: NSColor(hex: 0x3B4252),
        currentLineColor: NSColor.black.withAlphaComponent(0.05),
        gutterColor: NSColor(hex: 0x93A1A1),
        selectionColor: NSColor(hex: 0xEEE8D5),
        tokenColors: [
            .keyword: NSColor(hex: 0x859900),
            .string: NSColor(hex: 0x2AA198),
            .comment: NSColor(hex: 0x93A1A1),
            .number: NSColor(hex: 0xD33682),
            .type: NSColor(hex: 0xB58900),
            .function: NSColor(hex: 0x268BD2),
            .property: NSColor(hex: 0x6C71C4),
            .variable: NSColor(hex: 0x3B4252),
            .constant: NSColor(hex: 0xCB4B16),
            .operator: NSColor(hex: 0x859900),
            .punctuation: NSColor(hex: 0x657B83),
            .attribute: NSColor(hex: 0xB58900),
        ]
    )

    static let mono = Theme(
        id: "mono",
        name: "Mono",
        isDark: true,
        backgroundColor: NSColor(hex: 0x121212),
        foregroundColor: NSColor(hex: 0xE0E0E0),
        currentLineColor: NSColor.white.withAlphaComponent(0.05),
        gutterColor: NSColor(hex: 0x6E6E6E),
        selectionColor: NSColor.white.withAlphaComponent(0.14),
        tokenColors: [
            .keyword: NSColor(hex: 0xFFFFFF),
            .string: NSColor(hex: 0xB5B5B5),
            .comment: NSColor(hex: 0x6E6E6E),
            .number: NSColor(hex: 0xD0D0D0),
            .type: NSColor(hex: 0xFFFFFF),
            .function: NSColor(hex: 0xEDEDED),
            .property: NSColor(hex: 0xCFCFCF),
            .variable: NSColor(hex: 0xE0E0E0),
            .constant: NSColor(hex: 0xD0D0D0),
            .operator: NSColor(hex: 0x9E9E9E),
            .punctuation: NSColor(hex: 0x9E9E9E),
            .attribute: NSColor(hex: 0xBDBDBD),
        ]
    )
}

extension NSColor {
    // 0xRRGGBB convenience for theme definitions.
    convenience init(hex: UInt32) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255
        let g = CGFloat((hex >> 8) & 0xFF) / 255
        let b = CGFloat(hex & 0xFF) / 255
        self.init(srgbRed: r, green: g, blue: b, alpha: 1)
    }
}
