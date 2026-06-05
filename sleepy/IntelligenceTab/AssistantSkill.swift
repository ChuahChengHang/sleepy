//
//  AssistantSkill.swift
//  sleepy
//
//  One-tap actions for the assistant. Each skill is just a canned prompt that operates on the
//  focused file (whose contents the assistant receives as context), so the user can review, explain,
//  or refactor what they're looking at without typing the request each time.
//

import Foundation

nonisolated struct AssistantSkill: Identifiable, Hashable {
    let id: String
    let title: String
    let systemImage: String
    let prompt: String

    static let all: [AssistantSkill] = [
        .init(id: "explain", title: "Explain", systemImage: "text.magnifyingglass",
              prompt: "Explain what the focused file does, step by step, and call out anything subtle or risky."),
        .init(id: "review", title: "Review", systemImage: "checklist",
              prompt: "Review the focused file for bugs, edge cases, and code smells. List concrete issues and a suggested fix for each."),
        .init(id: "document", title: "Add Docs", systemImage: "text.book.closed",
              prompt: "Add concise doc comments to the focused file's public types and functions. Return only the changed declarations in fenced code blocks."),
        .init(id: "tests", title: "Write Tests", systemImage: "testtube.2",
              prompt: "Write unit tests for the focused file, covering the important edge cases. Match the project's apparent testing style."),
        .init(id: "refactor", title: "Refactor", systemImage: "wand.and.stars",
              prompt: "Suggest a cleaner, idiomatic refactor of the focused file. Briefly explain why, then show the improved code."),
    ]
}
