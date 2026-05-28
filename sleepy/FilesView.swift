//
//  FilesView.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 28/5/26.
//

import SwiftUI

struct FilesView: View {
    @State private var isAnimating: Bool = false
    var body: some View {
        HStack {
            RoundedRectangle(cornerRadius: 40)
                .fill(.ultraThinMaterial)
                .frame(width: 300, height: 810)
                .glassEffect(in: RoundedRectangle(cornerRadius: 40))
            RoundedRectangle(cornerRadius: 40)
                .fill(.ultraThinMaterial)
                .frame(maxWidth: .infinity, maxHeight: 810)
                .glassEffect(in: RoundedRectangle(cornerRadius: 40))
            Spacer()
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 3.0).repeatForever(autoreverses: true)) {
                isAnimating = true
            }
        }
    }
}

#Preview {
    FilesView()
}
