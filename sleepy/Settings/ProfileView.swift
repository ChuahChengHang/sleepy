//
//  ProfileView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI

struct ProfileView: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: 44))
                .foregroundStyle(.tint)
                .padding(.top, 8)
                .symbolEffect(.pulse)

            Text("sleepy")
                .font(.largeTitle)
                .bold()
            Text("A native macOS code editor, built from scratch in SwiftUI.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 10) {
                infoRow("Version", value: appVersion)
                infoRow("Workspace", value: workspace.folderURL?.path ?? "None open")
                infoRow("Open files", value: "\(workspace.openDocuments.count)")
                infoRow("Author", value: "Chuah Cheng Hang")
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(in: RoundedRectangle(cornerRadius: 20))

            Spacer()
            Button("Done") { dismiss() }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
        }
        .padding()
        .frame(width: 420, height: 380)
    }

    private func infoRow(_ label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

#Preview {
    ProfileView()
        .environment(Workspace())
}
