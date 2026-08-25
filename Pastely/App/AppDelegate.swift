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

  /// Pastely lives in the menu bar, so closing the settings window —
  /// the app's only window — must not take the app down with it.
  func applicationShouldTerminateAfterLastWindowClosed(
    _ sender: NSApplication
  ) -> Bool {
    false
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

    UpdaterService.shared.start()
  }
}
