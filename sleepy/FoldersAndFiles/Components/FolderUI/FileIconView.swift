//
//  FileIconView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 2/6/26.
//

import SwiftUI

// A per-file icon: a brand-coloured language badge (Swift bird, JS/TS wordmarks, Python, JSON,
// Markdown, Shell …) for source files, and a tinted SF Symbol for images / binaries / plain text.
// Rendered rather than bundled so the wordmarks stay crisp at any size with no asset wiring.
struct FileIconView: View {
    private let kind: FileKind
    private let language: Language
    private let fileExtension: String
    var size: CGFloat = 16

    init(url: URL, size: CGFloat = 16) {
        self.kind = FileKind.of(url)
        self.language = Language.detect(for: url)
        self.fileExtension = url.pathExtension.lowercased()
        self.size = size
    }

    init(document: EditorDocument, size: CGFloat = 16) {
        self.kind = document.fileKind
        self.language = document.language
        self.fileExtension = document.fileURL.pathExtension.lowercased()
        self.size = size
    }

    var body: some View {
        switch kind {
        case .image:
            symbol("photo", .teal)
        case .binary:
            binarySymbol
        case .text:
            LanguageBadge(language: language, size: size)
        }
    }

    @ViewBuilder
    private var binarySymbol: some View {
        switch fileExtension {
        case "pdf": symbol("doc.richtext", .red)
        case "zip", "gz", "tar", "dmg", "jar", "wasm": symbol("archivebox.fill", .brown)
        case "mp4", "mov": symbol("film.fill", .purple)
        case "mp3", "wav": symbol("music.note", .pink)
        case "ttf", "otf", "woff", "woff2": symbol("textformat", .secondary)
        default: symbol("doc.fill", .secondary)
        }
    }

    private func symbol(_ name: String, _ color: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: size * 0.9))
            .foregroundStyle(color)
            .frame(width: size, height: size)
    }
}

// The brand badge for a source language. Plain text falls back to a neutral document glyph.
private struct LanguageBadge: View {
    let language: Language
    let size: CGFloat

    var body: some View {
        switch language {
        case .swift:
            badge(Color(red: 0.94, green: 0.31, blue: 0.22)) {
                Image(systemName: "swift").foregroundStyle(.white)
            }
        case .javascript:
            badge(Color(red: 0.97, green: 0.87, blue: 0.12)) {
                Text("JS").foregroundStyle(.black)
            }
        case .typescript:
            badge(Color(red: 0.19, green: 0.47, blue: 0.78)) {
                Text("TS").foregroundStyle(.white)
            }
        case .python:
            badge(Color(red: 0.22, green: 0.46, blue: 0.67)) {
                Text("Py").foregroundStyle(Color(red: 1.0, green: 0.83, blue: 0.23))
            }
        case .json:
            badge(Color(white: 0.17)) {
                Text("{ }").foregroundStyle(Color(red: 0.97, green: 0.87, blue: 0.12))
            }
        case .markdown:
            badge(Color(white: 0.22)) {
                Text("M↓").foregroundStyle(.white)
            }
        case .shell:
            badge(.black) {
                Text(">_").foregroundStyle(.green)
            }
        case .c:
            badge(Color(red: 0.32, green: 0.45, blue: 0.70)) {
                Text("C").foregroundStyle(.white)
            }
        case .cpp:
            badge(Color(red: 0.0, green: 0.36, blue: 0.60)) {
                Text("C+").foregroundStyle(.white)
            }
        case .objc:
            badge(Color(red: 0.27, green: 0.46, blue: 0.78)) {
                Text("ObjC").foregroundStyle(.white)
            }
        case .rust:
            badge(Color(white: 0.13)) {
                Text("Rs").foregroundStyle(Color(red: 0.87, green: 0.34, blue: 0.16))
            }
        case .go:
            badge(Color(red: 0.0, green: 0.68, blue: 0.85)) {
                Text("Go").foregroundStyle(.white)
            }
        case .ruby:
            badge(Color(red: 0.70, green: 0.12, blue: 0.10)) {
                Text("Rb").foregroundStyle(.white)
            }
        case .java:
            badge(Color(red: 0.84, green: 0.30, blue: 0.18)) {
                Text("Jv").foregroundStyle(.white)
            }
        case .php:
            badge(Color(red: 0.47, green: 0.51, blue: 0.69)) {
                Text("php").foregroundStyle(.white)
            }
        case .lua:
            badge(Color(red: 0.0, green: 0.0, blue: 0.50)) {
                Text("Lua").foregroundStyle(.white)
            }
        case .html:
            badge(Color(red: 0.89, green: 0.31, blue: 0.16)) {
                Text("<>").foregroundStyle(.white)
            }
        case .css:
            badge(Color(red: 0.15, green: 0.44, blue: 0.78)) {
                Text("css").foregroundStyle(.white)
            }
        case .yaml, .toml:
            badge(Color(white: 0.25)) {
                Image(systemName: "list.bullet").foregroundStyle(.white)
            }
        case .plaintext:
            Image(systemName: "doc.text")
                .font(.system(size: size * 0.9))
                .foregroundStyle(.secondary)
                .frame(width: size, height: size)
        }
    }

    private func badge<Content: View>(_ color: Color, @ViewBuilder _ content: () -> Content) -> some View {
        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
            .fill(color)
            .frame(width: size, height: size)
            .overlay {
                content()
                    .font(.system(size: size * 0.46, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
            }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 10) {
        ForEach(Language.allCases) { language in
            HStack {
                FileIconView(url: URL(filePath: "/tmp/file.\(previewExtension(language))"), size: 22)
                Text(language.displayName)
            }
        }
        HStack { FileIconView(url: URL(filePath: "/tmp/photo.png"), size: 22); Text("Image") }
        HStack { FileIconView(url: URL(filePath: "/tmp/archive.zip"), size: 22); Text("Binary") }
    }
    .padding()
}

private func previewExtension(_ language: Language) -> String {
    switch language {
    case .swift: "swift"
    case .python: "py"
    case .javascript: "js"
    case .typescript: "ts"
    case .c: "c"
    case .cpp: "cpp"
    case .objc: "m"
    case .rust: "rs"
    case .go: "go"
    case .ruby: "rb"
    case .java: "java"
    case .php: "php"
    case .lua: "lua"
    case .json: "json"
    case .markdown: "md"
    case .shell: "sh"
    case .html: "html"
    case .css: "css"
    case .yaml: "yaml"
    case .toml: "toml"
    case .plaintext: "txt"
    }
}
