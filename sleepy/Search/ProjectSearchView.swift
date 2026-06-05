//
//  ProjectSearchView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI

struct ProjectSearchView: View {
    @Environment(Workspace.self) private var workspace
    @State private var search = ProjectSearch()
    var body: some View {
        RoundedRectangle(cornerRadius: 40)
            .fill(.ultraThinMaterial)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .glassEffect(in: RoundedRectangle(cornerRadius: 40))
            .overlay(content)
            .padding(.vertical)
    }

    private var content: some View {
        @Bindable var search = search
        return VStack(spacing: 10) {
            searchField(query: $search.query)

            if workspace.folderURL == nil {
                Spacer()
                ContentUnavailableView("No Workspace", systemImage: "xmark.circle", description: Text("Open a workspace in the Files tab to search."))
                Spacer()
            }else if search.isSearching {
                Spacer()
                ProgressView()
                Spacer()
            }else if search.hits.isEmpty {
                Spacer()
                ContentUnavailableView(
                    search.didSearch ? "No Results" : "Search the Workspace",
                    systemImage: "magnifyingglass",
                    description: Text(search.didSearch ? "Nothing matched “\(search.query)”." : "Find text across every file in the project.")
                )
                Spacer()
            }else {
                resultsList
            }
        }
        .padding(12)
    }

    private func searchField(query: Binding<String>) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search project…", text: query)
                .textFieldStyle(.plain)
                .onSubmit { search.search(in: workspace.folderURL) }
            if !query.wrappedValue.isEmpty {
                Button {
                    search.clear()
                }label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassEffect(in: Capsule())
        .onChange(of: search.query) {
            search.search(in: workspace.folderURL)
        }
    }

    private var resultsList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                ForEach(grouped, id: \.url) { group in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: "doc.text")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(group.url.lastPathComponent)
                                .font(.caption)
                                .bold()
                            Text("\(group.hits.count)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        ForEach(group.hits) { hit in
                            hitRow(hit)
                        }
                    }
                    .padding(10)
                    .glassEffect(in: RoundedRectangle(cornerRadius: 18))
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func hitRow(_ hit: SearchHit) -> some View {
        Button {
            workspace.open(hit.url, line: hit.lineNumber)
        }label: {
            HStack(alignment: .top, spacing: 8) {
                Text("\(hit.lineNumber)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 28, alignment: .trailing)
                Text(hit.line)
                    .font(.callout.monospaced())
                    .lineLimit(2)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var grouped: [(url: URL, hits: [SearchHit])] {
        Dictionary(grouping: search.hits, by: \.url)
            .map { (url: $0.key, hits: $0.value) }
            .sorted { $0.url.lastPathComponent.lowercased() < $1.url.lastPathComponent.lowercased() }
    }
}

#Preview {
    ProjectSearchView()
        .environment(Workspace())
}
