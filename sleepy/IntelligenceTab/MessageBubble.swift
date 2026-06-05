//
//  MessageBubble.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI

struct MessageBubble: View {
    let message: ChatModel.Message
    var body: some View {
        HStack(spacing: 0) {
            if message.role == .user { Spacer(minLength: 40) }
            bubble
            if message.role == .assistant { Spacer(minLength: 40) }
        }
        // New messages grow in from their own side rather than just appearing.
        .transition(.scale(scale: 0.94, anchor: message.role == .user ? .topTrailing : .topLeading)
            .combined(with: .opacity))
    }

    @ViewBuilder
    private var bubble: some View {
        if message.role == .assistant && message.text.isEmpty {
            ProgressView()
                .controlSize(.small)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .glassEffect(in: RoundedRectangle(cornerRadius: 18))
        }else {
            Text(message.text)
                .textSelection(.enabled)
                .font(message.role == .assistant ? .callout.monospaced() : .callout)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .glassEffect(
                    .regular.tint(message.role == .user ? Color.accentColor.opacity(0.25) : nil),
                    in: RoundedRectangle(cornerRadius: 18)
                )
        }
    }
}

#Preview {
    VStack {
        MessageBubble(message: ChatModel.Message(role: .user, text: "How do I read a file in Swift?"))
        MessageBubble(message: ChatModel.Message(role: .assistant, text: "Use String(contentsOf:encoding:)."))
    }
    .padding()
}
