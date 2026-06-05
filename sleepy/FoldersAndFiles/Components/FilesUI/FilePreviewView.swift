//
//  FilePreviewView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI
import AppKit

// Coarse classification so the editor can show an image / binary preview instead of trying to
// load non-text as a string. Unknown extensions are treated as text (the editor still surfaces
// a load error if that turns out wrong).
enum FileKind {
    case text, image, binary

    static func of(_ url: URL) -> FileKind {
        switch url.pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "gif", "heic", "heif", "bmp", "tiff", "tif", "webp", "icns":
            return .image
        case "pdf", "zip", "gz", "tar", "mp4", "mov", "mp3", "wav", "ttf", "otf", "woff", "woff2",
             "a", "o", "dylib", "class", "jar", "wasm", "bin", "exe", "dmg", "psd", "xcuserstate":
            return .binary
        default:
            return .text
        }
    }
}

struct FilePreviewView: View {
    let url: URL
    var body: some View {
        VStack(spacing: 16) {
            if FileKind.of(url) == .image, let image = NSImage(contentsOf: url) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding()
                    .glassEffect(in: RoundedRectangle(cornerRadius: 20))
                    .transition(.opacity.combined(with: .scale))
            }else {
                binaryCard
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var binaryCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "doc.badge.gearshape")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text(url.lastPathComponent)
                .font(.headline)
                .lineLimit(1)
                .truncationMode(.middle)
            Text(fileInfo)
                .font(.callout)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button {
                    NSWorkspace.shared.open(url)
                }label: {
                    Label("Open", systemImage: "arrow.up.forward.app")
                }
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }label: {
                    Label("Reveal", systemImage: "folder")
                }
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
        }
        .padding(28)
        .glassEffect(in: RoundedRectangle(cornerRadius: 24))
    }

    private var fileInfo: String {
        let kind = FileKind.of(url) == .image ? "Image" : "Binary file"
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize else { return kind }
        let formatted = ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
        return "\(kind) · \(formatted)"
    }
}

#Preview {
    FilePreviewView(url: URL(filePath: "/System/Library/CoreServices/SystemVersion.plist"))
}
