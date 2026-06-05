//
//  TerminalSurface.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import SwiftUI
import SwiftTerm

// Bridges one terminal tab's AppKit view into SwiftUI. The view is owned by the tab (so it
// persists across tab switches); this just mounts it.
struct TerminalSurface: NSViewRepresentable {
    let tab: TerminalTab

    func makeNSView(context: Context) -> LocalProcessTerminalView {
        tab.makeView()
    }

    func updateNSView(_ nsView: LocalProcessTerminalView, context: Context) {}
}
