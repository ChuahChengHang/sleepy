//
//  LaunchView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 30/5/26.
//

import SwiftUI

struct LaunchView: View {
    @State private var appear = false
    @State private var breathe = false

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: 50))
                .foregroundStyle(.white)
                .frame(width: 128, height: 128)
                .glassEffect(in: Circle())
                .shadow(color: .black.opacity(0.25), radius: 20, y: 8)
                .scaleEffect(appear ? 1 : 0.6)
                .scaleEffect(breathe ? 1.05 : 0.95)
                .opacity(appear ? 1 : 0)

            VStack(spacing: 6) {
                Text("sleepy")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Loading your workspace…")
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.7))
            }
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 14)
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                appear = true
            }
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                breathe = true
            }
        }
    }
}

#Preview {
    LaunchView()
}
