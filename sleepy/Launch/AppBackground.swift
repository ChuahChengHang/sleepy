//
//  AppBackground.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 30/5/26.
//

import SwiftUI

struct AppBackground: View {
    var body: some View {
        MeshGradient(
            width: 3,
            height: 3,
            points: [
                [0.0, 0.0], [0.5, 0.0], [1.0, 0.0],
                [0.0, 0.5], [0.5, 0.5], [1.0, 0.5],
                [0.0, 1.0], [0.5, 1.0], [1.0, 1.0]
            ],
            colors: [
                Color(red: 0.20, green: 0.16, blue: 0.30),
                Color(red: 0.25, green: 0.22, blue: 0.45),
                Color(red: 0.18, green: 0.28, blue: 0.50),

                Color(red: 0.22, green: 0.20, blue: 0.35),
                Color(red: 0.40, green: 0.45, blue: 0.75),
                Color(red: 0.25, green: 0.40, blue: 0.65),

                Color(red: 0.18, green: 0.16, blue: 0.28),
                Color(red: 0.22, green: 0.35, blue: 0.55),
                Color(red: 0.18, green: 0.28, blue: 0.45)
            ]
        )
        .ignoresSafeArea()
        .blur(radius: 14)
    }
}

#Preview {
    AppBackground()
}
