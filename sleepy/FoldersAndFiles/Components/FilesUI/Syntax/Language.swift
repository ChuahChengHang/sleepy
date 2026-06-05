//
//  Language.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import Foundation

// A source language. Detection maps a file (extension / name / shebang) to one of these, and
// each carries the lexical rules the scanner highlighter needs.
enum Language: String, CaseIterable, Identifiable {
    case swift, python, javascript, typescript
    case c, cpp, objc, rust, go, ruby, java, php, lua
    case json, markdown, shell, html, css, yaml, toml, plaintext

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .swift: "Swift"
        case .python: "Python"
        case .javascript: "JavaScript"
        case .typescript: "TypeScript"
        case .c: "C"
        case .cpp: "C++"
        case .objc: "Objective-C"
        case .rust: "Rust"
        case .go: "Go"
        case .ruby: "Ruby"
        case .java: "Java"
        case .php: "PHP"
        case .lua: "Lua"
        case .json: "JSON"
        case .markdown: "Markdown"
        case .shell: "Shell"
        case .html: "HTML"
        case .css: "CSS"
        case .yaml: "YAML"
        case .toml: "TOML"
        case .plaintext: "Plain Text"
        }
    }

    // The language identifier the LSP spec expects in `textDocument/didOpen` — mostly the raw
    // value, but a few have canonical names that differ (objc, shell).
    var lspLanguageId: String {
        switch self {
        case .objc: "objective-c"
        case .shell: "shellscript"
        default: rawValue
        }
    }

    // MARK: - Detection

    static func detect(for url: URL, firstLine: String? = nil) -> Language {
        switch url.pathExtension.lowercased() {
        case "swift": return .swift
        case "py", "pyw": return .python
        case "js", "jsx", "mjs", "cjs": return .javascript
        case "ts", "tsx": return .typescript
        case "c", "h": return .c
        case "cpp", "cc", "cxx", "c++", "hpp", "hh", "hxx": return .cpp
        case "m", "mm": return .objc
        case "rs": return .rust
        case "go": return .go
        case "rb": return .ruby
        case "java": return .java
        case "php": return .php
        case "lua": return .lua
        case "json": return .json
        case "md", "markdown": return .markdown
        case "sh", "bash", "zsh": return .shell
        case "html", "htm": return .html
        case "css": return .css
        case "yml", "yaml": return .yaml
        case "toml": return .toml
        default: break
        }

        switch url.lastPathComponent.lowercased() {
        case "package.swift": return .swift
        case "makefile", "dockerfile": return .shell
        case "cargo.toml", "pyproject.toml": return .toml
        case ".zshrc", ".bashrc", ".bash_profile", ".profile": return .shell
        default: break
        }

        if let firstLine, firstLine.hasPrefix("#!") {
            if firstLine.contains("python") { return .python }
            if firstLine.contains("node") { return .javascript }
            if firstLine.contains("swift") { return .swift }
            if firstLine.contains("ruby") { return .ruby }
            if firstLine.contains("php") { return .php }
            if firstLine.contains("lua") { return .lua }
            if firstLine.contains("bash") || firstLine.contains("/sh") || firstLine.contains("zsh") { return .shell }
        }

        return .plaintext
    }

    // MARK: - Lexical rules for the scanner highlighter

    var syntax: LanguageSyntax {
        switch self {
        case .swift:
            LanguageSyntax(
                keywords: ["associatedtype", "class", "deinit", "enum", "extension", "fileprivate", "func", "import", "init", "inout", "internal", "let", "open", "operator", "private", "protocol", "public", "rethrows", "static", "struct", "subscript", "typealias", "var", "actor", "async", "await", "break", "case", "continue", "default", "defer", "do", "else", "fallthrough", "for", "guard", "if", "in", "repeat", "return", "switch", "where", "while", "as", "catch", "is", "throw", "throws", "try", "any", "some", "nil", "self", "Self", "super", "true", "false", "nonisolated", "@MainActor"],
                lineComment: "//",
                blockComment: ("/*", "*/"),
                stringDelimiters: ["\""],
                punctuation: true
            )
        case .python:
            LanguageSyntax(
                keywords: ["and", "as", "assert", "async", "await", "break", "class", "continue", "def", "del", "elif", "else", "except", "finally", "for", "from", "global", "if", "import", "in", "is", "lambda", "nonlocal", "not", "or", "pass", "raise", "return", "try", "while", "with", "yield", "None", "True", "False", "self"],
                lineComment: "#",
                blockComment: nil,
                stringDelimiters: ["\"", "'"],
                punctuation: true
            )
        case .javascript, .typescript:
            LanguageSyntax(
                keywords: ["break", "case", "catch", "class", "const", "continue", "debugger", "default", "delete", "do", "else", "export", "extends", "finally", "for", "function", "if", "import", "in", "instanceof", "let", "new", "return", "super", "switch", "this", "throw", "try", "typeof", "var", "void", "while", "with", "yield", "async", "await", "of", "static", "get", "set", "null", "undefined", "true", "false", "interface", "type", "enum", "implements", "namespace", "declare", "readonly", "public", "private", "protected"],
                lineComment: "//",
                blockComment: ("/*", "*/"),
                stringDelimiters: ["\"", "'", "`"],
                punctuation: true
            )
        case .c:
            LanguageSyntax(
                keywords: ["auto", "break", "case", "char", "const", "continue", "default", "do", "double", "else", "enum", "extern", "float", "for", "goto", "if", "inline", "int", "long", "register", "restrict", "return", "short", "signed", "sizeof", "static", "struct", "switch", "typedef", "union", "unsigned", "void", "volatile", "while", "include", "define", "ifdef", "ifndef", "endif", "pragma", "NULL", "true", "false"],
                lineComment: "//",
                blockComment: ("/*", "*/"),
                stringDelimiters: ["\"", "'"],
                punctuation: true
            )
        case .cpp, .objc:
            LanguageSyntax(
                keywords: ["auto", "bool", "break", "case", "catch", "char", "class", "const", "constexpr", "continue", "default", "delete", "do", "double", "else", "enum", "explicit", "export", "extern", "false", "float", "for", "friend", "goto", "if", "inline", "int", "long", "mutable", "namespace", "new", "noexcept", "nullptr", "operator", "override", "private", "protected", "public", "return", "short", "signed", "sizeof", "static", "struct", "switch", "template", "this", "throw", "true", "try", "typedef", "typename", "union", "unsigned", "using", "virtual", "void", "volatile", "while", "include", "define", "import", "interface", "implementation", "self", "nil"],
                lineComment: "//",
                blockComment: ("/*", "*/"),
                stringDelimiters: ["\"", "'"],
                punctuation: true
            )
        case .rust:
            LanguageSyntax(
                keywords: ["as", "async", "await", "break", "const", "continue", "crate", "dyn", "else", "enum", "extern", "false", "fn", "for", "if", "impl", "in", "let", "loop", "match", "mod", "move", "mut", "pub", "ref", "return", "self", "Self", "static", "struct", "super", "trait", "true", "type", "unsafe", "use", "where", "while", "Some", "None", "Ok", "Err", "Box", "Vec", "String"],
                lineComment: "//",
                blockComment: ("/*", "*/"),
                stringDelimiters: ["\""],
                punctuation: true
            )
        case .go:
            LanguageSyntax(
                keywords: ["break", "case", "chan", "const", "continue", "default", "defer", "else", "fallthrough", "for", "func", "go", "goto", "if", "import", "interface", "map", "package", "range", "return", "select", "struct", "switch", "type", "var", "nil", "true", "false", "iota", "make", "new", "len", "cap", "append", "string", "int", "bool", "error"],
                lineComment: "//",
                blockComment: ("/*", "*/"),
                stringDelimiters: ["\"", "`"],
                punctuation: true
            )
        case .ruby:
            LanguageSyntax(
                keywords: ["def", "end", "class", "module", "if", "elsif", "else", "unless", "case", "when", "while", "until", "for", "in", "do", "begin", "rescue", "ensure", "retry", "raise", "return", "yield", "then", "self", "nil", "true", "false", "and", "or", "not", "require", "require_relative", "attr_accessor", "attr_reader", "attr_writer", "puts", "print", "lambda", "proc", "new", "super"],
                lineComment: "#",
                blockComment: nil,
                stringDelimiters: ["\"", "'"],
                punctuation: true
            )
        case .java:
            LanguageSyntax(
                keywords: ["abstract", "assert", "boolean", "break", "byte", "case", "catch", "char", "class", "const", "continue", "default", "do", "double", "else", "enum", "extends", "final", "finally", "float", "for", "if", "implements", "import", "instanceof", "int", "interface", "long", "native", "new", "package", "private", "protected", "public", "return", "short", "static", "strictfp", "super", "switch", "synchronized", "this", "throw", "throws", "transient", "try", "void", "volatile", "while", "var", "true", "false", "null", "record", "sealed"],
                lineComment: "//",
                blockComment: ("/*", "*/"),
                stringDelimiters: ["\""],
                punctuation: true
            )
        case .php:
            LanguageSyntax(
                keywords: ["abstract", "and", "array", "as", "break", "callable", "case", "catch", "class", "clone", "const", "continue", "declare", "default", "do", "echo", "else", "elseif", "empty", "enddeclare", "endfor", "endforeach", "endif", "endswitch", "endwhile", "extends", "final", "finally", "fn", "for", "foreach", "function", "global", "if", "implements", "include", "instanceof", "interface", "isset", "list", "namespace", "new", "or", "print", "private", "protected", "public", "require", "return", "static", "switch", "throw", "trait", "try", "use", "var", "while", "yield", "null", "true", "false"],
                lineComment: "//",
                blockComment: ("/*", "*/"),
                stringDelimiters: ["\"", "'"],
                punctuation: true
            )
        case .lua:
            LanguageSyntax(
                keywords: ["and", "break", "do", "else", "elseif", "end", "false", "for", "function", "goto", "if", "in", "local", "nil", "not", "or", "repeat", "return", "then", "true", "until", "while", "self"],
                lineComment: "--",
                blockComment: ("--[[", "]]"),
                stringDelimiters: ["\"", "'"],
                punctuation: true
            )
        case .json:
            LanguageSyntax(
                keywords: ["true", "false", "null"],
                lineComment: nil,
                blockComment: nil,
                stringDelimiters: ["\""],
                punctuation: true
            )
        case .shell:
            LanguageSyntax(
                keywords: ["if", "then", "else", "elif", "fi", "case", "esac", "for", "while", "until", "do", "done", "in", "function", "return", "export", "local", "readonly", "echo", "cd", "source"],
                lineComment: "#",
                blockComment: nil,
                stringDelimiters: ["\"", "'"],
                punctuation: false
            )
        case .html:
            LanguageSyntax(
                keywords: [],
                lineComment: nil,
                blockComment: ("<!--", "-->"),
                stringDelimiters: ["\"", "'"],
                punctuation: false
            )
        case .css:
            LanguageSyntax(
                keywords: ["important", "inherit", "initial", "none", "auto", "flex", "grid", "block", "inline", "absolute", "relative", "fixed"],
                lineComment: nil,
                blockComment: ("/*", "*/"),
                stringDelimiters: ["\"", "'"],
                punctuation: true
            )
        case .yaml, .toml:
            LanguageSyntax(
                keywords: ["true", "false", "null", "yes", "no"],
                lineComment: "#",
                blockComment: nil,
                stringDelimiters: ["\"", "'"],
                punctuation: false
            )
        case .markdown, .plaintext:
            LanguageSyntax(keywords: [], lineComment: nil, blockComment: nil, stringDelimiters: [], punctuation: false)
        }
    }
}

// The lexical surface the generic scanner highlighter needs to tokenize a language.
struct LanguageSyntax {
    var keywords: Set<String>
    var lineComment: String?
    var blockComment: (open: String, close: String)?
    var stringDelimiters: [Character]
    var punctuation: Bool
}
