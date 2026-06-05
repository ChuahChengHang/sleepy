//
//  SyntaxHighlighting.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import Foundation

// One coloured span the editor paints onto its NSTextStorage. Ranges are UTF-16 (NSString)
// units so they line up with TextKit.
struct SyntaxToken {
    let range: NSRange
    let type: TokenType
}

// The seam between the editor and whatever engine colours the buffer. A tree-sitter-backed
// implementation can replace the scanner without the editor changing.
protocol SyntaxHighlighting {
    func tokens(for text: String, language: Language) -> [SyntaxToken]
}

// A from-scratch lexical highlighter: comments, strings, numbers, keywords, and light
// heuristics (Capitalised → type, name before "(" → function call). No dependencies.
struct ScannerHighlighter: SyntaxHighlighting {
    func tokens(for text: String, language: Language) -> [SyntaxToken] {
        let syntax = language.syntax
        guard language != .plaintext, language != .markdown else { return [] }

        let ns = text as NSString
        let length = ns.length
        var tokens: [SyntaxToken] = []
        var i = 0

        while i < length {
            let c = ns.character(at: i)

            if let marker = syntax.lineComment, matches(marker, in: ns, at: i) {
                let start = i
                while i < length && ns.character(at: i) != 10 { i += 1 }
                tokens.append(SyntaxToken(range: NSRange(location: start, length: i - start), type: .comment))
                continue
            }

            if let block = syntax.blockComment, matches(block.open, in: ns, at: i) {
                let start = i
                i += (block.open as NSString).length
                while i < length && !matches(block.close, in: ns, at: i) { i += 1 }
                if i < length { i += (block.close as NSString).length }
                tokens.append(SyntaxToken(range: NSRange(location: start, length: i - start), type: .comment))
                continue
            }

            if isStringDelimiter(c, in: syntax) {
                let start = i
                i += 1
                while i < length {
                    let cc = ns.character(at: i)
                    if cc == 92 { i += 2; continue } // backslash escapes the next char.
                    i += 1
                    if cc == c { break }
                }
                tokens.append(SyntaxToken(range: NSRange(location: start, length: min(i, length) - start), type: .string))
                continue
            }

            if isDigit(c) {
                let start = i
                i += 1
                while i < length && isNumberPart(ns.character(at: i)) { i += 1 }
                tokens.append(SyntaxToken(range: NSRange(location: start, length: i - start), type: .number))
                continue
            }

            if isIdentifierStart(c) {
                let start = i
                i += 1
                while i < length && isIdentifierPart(ns.character(at: i)) { i += 1 }
                let word = ns.substring(with: NSRange(location: start, length: i - start))
                let type = classify(word, syntax: syntax, in: ns, after: i, length: length)
                if type != .plain {
                    tokens.append(SyntaxToken(range: NSRange(location: start, length: i - start), type: type))
                }
                continue
            }

            i += 1
        }
        return tokens
    }

    // MARK: - Classification

    private func classify(_ word: String, syntax: LanguageSyntax, in ns: NSString, after index: Int, length: Int) -> TokenType {
        if syntax.keywords.contains(word) { return .keyword }
        if let first = word.unicodeScalars.first, first.properties.isUppercase { return .type }
        if nextNonSpace(in: ns, from: index, length: length) == 40 { return .function } // '('
        return .plain
    }

    // MARK: - Character helpers (UTF-16 code units)

    private func isIdentifierStart(_ c: unichar) -> Bool {
        (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95
    }
    private func isIdentifierPart(_ c: unichar) -> Bool {
        isIdentifierStart(c) || isDigit(c)
    }
    private func isDigit(_ c: unichar) -> Bool { c >= 48 && c <= 57 }
    private func isNumberPart(_ c: unichar) -> Bool {
        isDigit(c) || c == 46 || c == 95 ||
        (c >= 97 && c <= 102) || (c >= 65 && c <= 70) || c == 120 || c == 88 // hex digits, x/X
    }

    private func isStringDelimiter(_ c: unichar, in syntax: LanguageSyntax) -> Bool {
        for delimiter in syntax.stringDelimiters {
            if let scalar = delimiter.unicodeScalars.first, unichar(scalar.value) == c { return true }
        }
        return false
    }

    private func matches(_ token: String, in ns: NSString, at index: Int) -> Bool {
        let tokenNS = token as NSString
        guard index + tokenNS.length <= ns.length else { return false }
        return ns.substring(with: NSRange(location: index, length: tokenNS.length)) == token
    }

    private func nextNonSpace(in ns: NSString, from index: Int, length: Int) -> unichar {
        var j = index
        while j < length {
            let c = ns.character(at: j)
            if c == 32 || c == 9 { j += 1; continue }
            return c
        }
        return 0
    }
}
