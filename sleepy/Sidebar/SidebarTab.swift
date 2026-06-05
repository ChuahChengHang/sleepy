//
//  SidebarTab.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import Foundation

// The mutually-exclusive panels the sidebar switches between. One source of truth instead of
// a bool per tab.
enum SidebarTab {
    case files
    case sourceControl
    case search
    case intelligence
}
