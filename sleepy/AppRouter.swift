//
//  AppRouter.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 2/6/26.
//

import SwiftUI
import Observation

// Which workspace panel is showing. Lifted out of ContentView so the menu-bar commands can switch
// tabs too, and shared via the environment.
@MainActor
@Observable
final class AppRouter {
    var selectedTab: SidebarTab = .files
    // Drives the File ▸ Add Package Dependency… sheet (presented by ContentView).
    var showAddPackage = false
}
