//
//  AppDelegate.swift
//  Pastely
//

import AppKit
import SwiftData

final class AppDelegate: NSObject, NSApplicationDelegate {
  private var clipboardMonitor: ClipboardMonitor?
  private var cleanupService: ClipboardCleanupService?

  func applicationDidFinishLaunching(_ notification: Notification) {
    AppPreferences.registerDefaults()
    NSApp.setActivationPolicy(.accessory)

    StatusBarManager.shared.setupStatusBar()
    setupServices()
  }

  private func setupServices() {
    let modelContainer = PastelyApp.sharedModelContainer
    let context = modelContainer.mainContext

    let monitor = ClipboardMonitor(modelContext: context)
    clipboardMonitor = monitor
    monitor.startMonitoring()

    let cleanup = ClipboardCleanupService(modelContext: context)
    cleanupService = cleanup
    cleanup.startPeriodicCleanup()

    ClipboardHistoryWindowManager.shared.setup(with: modelContainer)

    KeyboardShortcutManager.shared.onHotKeyPressed = {
      ClipboardHistoryWindowManager.shared.toggleWindow()
    }
    KeyboardShortcutManager.shared.registerHotKey()
  }
}
