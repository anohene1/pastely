//
//  AppLogger.swift
//  Pastely
//

import OSLog

enum AppLogger {
    private static let subsystem = Bundle.main.bundleIdentifier
        ?? "anohene.Pastely"

    static let lifecycle = Logger(
        subsystem: subsystem,
        category: "Lifecycle"
    )
    static let clipboard = Logger(
        subsystem: subsystem,
        category: "Clipboard"
    )
    static let persistence = Logger(
        subsystem: subsystem,
        category: "Persistence"
    )
}
