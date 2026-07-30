//
//  HistoryWindowPreferences.swift
//  Pastely
//

import Foundation

enum HistoryWindowPosition: String, CaseIterable, Identifiable {
    case bottom
    case top
    case left
    case right

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .bottom: "Bottom"
        case .top: "Top"
        case .left: "Left"
        case .right: "Right"
        }
    }

    var isVertical: Bool {
        self == .left || self == .right
    }
}

enum HistoryWindowAnimation: String, CaseIterable, Identifiable {
    case scale
    case slide

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .scale: "Scale"
        case .slide: "Slide"
        }
    }
}

enum HistoryWindowStyle: String, CaseIterable, Identifiable {
    case floating
    case edgePanel

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .floating: "Floating"
        case .edgePanel: "Notification Center"
        }
    }
}
