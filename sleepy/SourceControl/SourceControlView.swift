//
//  SourceControlView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI

struct SourceControlView: View {
    @Environment(Workspace.self) private var workspace
    @State private var git = GitService()
    @State private var selectedChange: GitChange?
    @State private var selectedCommit: GitCommit?
    @State private var reviewingAll = false
    @State private var diffText: String = ""
    // Bumped on every diff load so a slower earlier load can't clobber a newer selection.
    @State private var diffLoadToken = 0
    @State private var leftMode: LeftMode = .changes
    @State private var showNewBranch = false
    @State private var newBranchName = ""
    @State private var changeToDiscard: GitChange?

    @State private var listWidth: CGFloat = 340
    @State private var dragStartWidth: CGFloat?

    private enum LeftMode: String, CaseIterable, Identifiable {
        case changes = "Changes"
        case history = "History"
        var id: String { rawValue }
    }

    private let minListWidth: CGFloat = 260
    private let maxListWidth: CGFloat = 600

    var body: some View {
        HStack {
            RoundedRectangle(cornerRadius: 40)
                .fill(.ultraThinMaterial)
                .frame(maxWidth: listWidth, maxHeight: .infinity)
                .glassEffect(in: RoundedRectangle(cornerRadius: 40))
                .overlay(changesPane)
                .overlay(alignment: .trailing) {
                    resizeEdge
                }
                .padding(.vertical)

            RoundedRectangle(cornerRadius: 40)
                .fill(.ultraThinMaterial)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .glassEffect(in: RoundedRectangle(cornerRadius: 40))
                .overlay(
                    GitDiffView(
                        diff: diffText,
                        change: selectedChange,
                        commit: selectedCommit,
                        allChangesCount: reviewingAll ? git.changedFileCount : nil
                    )
                )
                .overlay(alignment: .leading) {
                    resizeEdge
                }
                .padding(.vertical)
        }
        .onAppear {
            git.updateWorkspace(workspace.folderURL)
            ensureSelection()
        }
        .onChange(of: workspace.folderURL) {
            clearSelection()
            git.updateWorkspace(workspace.folderURL)
            ensureSelection()
        }
        .onChange(of: leftMode) {
            clearSelection()
            ensureSelection()
        }
        .onChange(of: git.changeToken) {
            // The working tree changed: refresh whatever's on screen (commit diffs are immutable).
            if reviewingAll {
                loadDiff { await git.combinedDiffAsync() }
            }else if let change = selectedChange {
                if git.contains(change) {
                    loadDiff { await git.diffAsync(for: change) }
                }else {
                    clearSelection()
                }
            }
            ensureSelection()
        }
        .alert("Git Error", isPresented: showError) {
            Button("OK", role: .cancel) { git.lastError = nil }
        }message: {
            Text(git.lastError ?? "")
        }
        .alert("New Branch", isPresented: $showNewBranch) {
            TextField("Branch name", text: $newBranchName)
            Button("Create") {
                let name = newBranchName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { git.createBranch(name) }
                newBranchName = ""
            }
            Button("Cancel", role: .cancel) { newBranchName = "" }
        }
        .confirmationDialog(
            "Discard changes to “\(changeToDiscard?.fileName ?? "")”?",
            isPresented: discardPresented,
            titleVisibility: .visible
        ) {
            Button("Discard Changes", role: .destructive) {
                if let change = changeToDiscard { git.discard(change) }
                changeToDiscard = nil
            }
            Button("Cancel", role: .cancel) { changeToDiscard = nil }
        }message: {
            Text("This cannot be undone.")
        }
    }

    private var discardPresented: Binding<Bool> {
        Binding(get: { changeToDiscard != nil }, set: { if !$0 { changeToDiscard = nil } })
    }

    @ViewBuilder
    private var changesPane: some View {
        if workspace.folderURL == nil {
            ContentUnavailableView {
                Label("No Workspace", systemImage: "xmark.circle")
            }description: {
                Text("Open a workspace in the Files tab to use source control.")
            }
        }else if !git.isRepository {
            ContentUnavailableView {
                Label("Not a Git Repository", systemImage: "arrow.triangle.branch")
            }description: {
                Button {
                    git.initRepository()
                }label: {
                    Text("Initialize Repository")
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
            }
        }else {
            repositoryPane
        }
    }

    private var repositoryPane: some View {
        VStack(spacing: 8) {
            header
            Picker("", selection: $leftMode.animation(.smooth(duration: 0.2))) {
                ForEach(LeftMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            switch leftMode {
            case .changes: changesList
            case .history: historyList
            }

            if leftMode == .changes {
                commitBox
            }
        }
        .padding(8)
    }

    @ViewBuilder
    private var changesList: some View {
        if git.hasChanges {
            ScrollView {
                GlassEffectContainer(spacing: 8) {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        allChangesRow
                        if !git.stagedChanges.isEmpty {
                            changeSection(title: "Staged Changes", changes: git.stagedChanges, staged: true)
                        }
                        if !git.unstagedChanges.isEmpty {
                            changeSection(title: "Changes", changes: git.unstagedChanges, staged: false)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .scrollIndicators(.hidden)
        }else {
            Spacer()
            ContentUnavailableView {
                Label("No Changes", systemImage: "checkmark.circle")
            }description: {
                Text("Your working tree is clean.")
            }
            Spacer()
        }
    }

    @ViewBuilder
    private var historyList: some View {
        if git.commits.isEmpty {
            Spacer()
            ContentUnavailableView("No Commits", systemImage: "clock", description: Text("This repository has no history yet."))
            Spacer()
        }else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(git.commits) { commit in
                        Button {
                            selectCommit(commit)
                        }label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(commit.subject)
                                    .lineLimit(2)
                                HStack(spacing: 6) {
                                    Text(commit.hash)
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.tint)
                                    Text(commit.author)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Text(commit.date)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background {
                                if selectedCommit?.id == commit.id {
                                    RoundedRectangle(cornerRadius: 16).fill(.white.opacity(0.08))
                                }
                            }
                            .glassEffect(in: RoundedRectangle(cornerRadius: 16))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach(git.branches, id: \.self) { branch in
                    Button {
                        git.checkout(branch)
                    }label: {
                        Label(branch, systemImage: branch == git.currentBranch ? "checkmark" : "arrow.triangle.branch")
                    }
                }
                Divider()
                Button("New Branch…") { showNewBranch = true }
            }label: {
                Label {
                    HStack(spacing: 6) {
                        Text(git.currentBranch ?? "detached")
                            .lineLimit(1)
                            .truncationMode(.middle)
                        if git.hasUpstream, git.behindCount > 0 {
                            Text("↓\(git.behindCount)").foregroundStyle(.secondary)
                        }
                        if git.hasUpstream, git.aheadCount > 0 {
                            Text("↑\(git.aheadCount)").foregroundStyle(.secondary)
                        }
                    }
                } icon: {
                    Image(systemName: "arrow.triangle.branch")
                }
                .bold()
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassEffect(in: RoundedRectangle(cornerRadius: 40))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)

            Menu {
                Button {
                    git.stash()
                }label: {
                    Label("Stash Changes", systemImage: "tray.and.arrow.down")
                }
                .disabled(!git.hasChanges)
                Button {
                    git.stashPop()
                }label: {
                    Label("Pop Latest Stash", systemImage: "tray.and.arrow.up")
                }
                .disabled(git.stashCount == 0)
            }label: {
                Image(systemName: "tray")
                    .frame(width: 38, height: 38)
                    .overlay(alignment: .topTrailing) {
                        if git.stashCount > 0 {
                            Text("\(git.stashCount)")
                                .font(.system(size: 9, weight: .bold))
                                .padding(3)
                                .background(Circle().fill(.tint))
                                .offset(x: 2, y: -2)
                        }
                    }
                    .glassEffect(in: Circle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .help("Stash")

            networkButton("arrow.down.circle", help: "Pull") { git.pull() }
            networkButton("arrow.up.circle", help: "Push") { git.push() }
            networkButton(git.isBusy ? "circle.dotted" : "arrow.clockwise", help: "Refresh / Fetch") {
                git.fetch()
                git.refresh()
            }
        }
        .disabled(git.isBusy)
        .animation(.smooth(duration: 0.2), value: git.isBusy)
    }

    private func networkButton(_ systemName: String, help: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
        }label: {
            Image(systemName: systemName)
                .frame(width: 38, height: 38)
                .contentShape(Circle())
                .symbolEffect(.pulse, isActive: git.isBusy)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .help(help)
    }

    // The workspace-wide review entry — every changed file's diff in one comparison.
    private var allChangesRow: some View {
        Button {
            selectAllChanges()
        }label: {
            HStack(spacing: 8) {
                Image(systemName: "rectangle.stack")
                    .foregroundStyle(.tint)
                Text("All Changes")
                    .bold()
                Spacer()
                Text("\(git.changedFileCount)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background {
                if reviewingAll {
                    RoundedRectangle(cornerRadius: 20).fill(.white.opacity(0.08))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassEffect(in: RoundedRectangle(cornerRadius: 20))
    }

    @ViewBuilder
    private func changeSection(title: String, changes: [GitChange], staged: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(.caption)
                    .bold()
                    .foregroundStyle(.secondary)
                Spacer()
                Button(staged ? "Unstage All" : "Stage All") {
                    staged ? git.unstageAll() : git.stageAll()
                }
                .font(.caption)
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
            }
            .padding(.horizontal, 8)

            ForEach(changes) { change in
                ChangeRow(
                    change: change,
                    isSelected: selectedChange == change,
                    git: git,
                    onSelect: { selectChange(change) },
                    onDiscard: { changeToDiscard = change }
                )
                .glassEffect(in: RoundedRectangle(cornerRadius: 20))
                .transition(.asymmetric(insertion: .opacity, removal: .identity))
            }
        }
    }

    private var commitBox: some View {
        VStack(spacing: 8) {
            TextField("Message (⌘↵ to commit)", text: $git.commitMessage, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...4)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .glassEffect(in: RoundedRectangle(cornerRadius: 20))

            Toggle(isOn: $git.amend) {
                Text("Amend last commit")
                    .font(.caption)
            }
            .toggleStyle(.checkbox)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onChange(of: git.amend) { _, on in
                // Pre-fill the previous message so an amend can keep it.
                if on, git.commitMessage.isEmpty { git.commitMessage = git.lastCommitSubject ?? "" }
            }

            Button {
                commit()
            }label: {
                Label(commitButtonTitle, systemImage: "checkmark")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(!git.canCommit)
        }
    }

    // "Amend Commit" / "Commit 3 Files" / "Commit" — reflects what the button will actually do.
    private var commitButtonTitle: String {
        if git.amend { return "Amend Commit" }
        let count = git.stagedChanges.count
        guard count > 0 else { return "Commit" }
        return "Commit \(count) File\(count == 1 ? "" : "s")"
    }

    private func commit() {
        git.commit()
        clearSelection()
    }

    private func selectChange(_ change: GitChange) {
        reviewingAll = false
        selectedCommit = nil
        selectedChange = change
        loadDiff { await git.diffAsync(for: change) }
    }

    private func selectCommit(_ commit: GitCommit) {
        reviewingAll = false
        selectedChange = nil
        selectedCommit = commit
        loadDiff { await git.showAsync(commit) }
    }

    private func selectAllChanges() {
        selectedChange = nil
        selectedCommit = nil
        reviewingAll = true
        loadDiff { await git.combinedDiffAsync() }
    }

    private func clearSelection() {
        selectedChange = nil
        selectedCommit = nil
        reviewingAll = false
        diffLoadToken += 1 // invalidate any in-flight load
        diffText = ""
    }

    // Load a diff off the main actor and apply it only if it's still the latest request.
    private func loadDiff(_ producer: @escaping () async -> String) {
        diffLoadToken += 1
        let token = diffLoadToken
        Task {
            let text = await producer()
            if token == diffLoadToken { diffText = text }
        }
    }

    // Default to the whole-workspace review whenever nothing else is picked and there are changes,
    // so opening the tab lands on the global comparison (Xcode-style).
    private func ensureSelection() {
        guard leftMode == .changes, !reviewingAll, selectedChange == nil, selectedCommit == nil else { return }
        if git.hasChanges { selectAllChanges() }
    }

    private var showError: Binding<Bool> {
        Binding(get: { git.lastError != nil }, set: { if !$0 { git.lastError = nil } })
    }

    private var resizeEdge: some View {
        Color.clear
            .frame(width: 16)
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { value in
                        let start = dragStartWidth ?? listWidth
                        if dragStartWidth == nil { dragStartWidth = listWidth }
                        let proposed = (start + value.translation.width).rounded()
                        listWidth = min(max(proposed, minListWidth), maxListWidth)
                    }
                    .onEnded { _ in
                        dragStartWidth = nil
                    }
            )
            #if os(macOS)
            .onHover { hovering in
                if hovering {
                    NSCursor.resizeLeftRight.push()
                } else {
                    NSCursor.pop()
                }
            }
            #endif
    }
}

#Preview {
    SourceControlView()
        .environment(Workspace())
}
