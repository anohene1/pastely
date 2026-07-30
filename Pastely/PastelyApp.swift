//
//  PastelyApp.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import SwiftUI
import SwiftData

@main
struct PastelyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    static let sharedModelContainer: ModelContainer = {
        let schema = Schema([
            ClipboardItem.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        // Settings window
        Settings {
            SettingsView()
                .modelContainer(PastelyApp.sharedModelContainer)
                .environment(\.modelContext, PastelyApp.sharedModelContainer.mainContext)
        }
    }
}

// App Delegate to handle app lifecycle
class AppDelegate: NSObject, NSApplicationDelegate {
    private var clipboardMonitor: ClipboardMonitor?
    private var cleanupService: ClipboardCleanupService?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppPreferences.registerDefaults()

        // Hide from dock
        NSApp.setActivationPolicy(.accessory)
        
        // Setup status bar
        StatusBarManager.shared.setupStatusBar()

        // Setup services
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

        // Setup window manager
        ClipboardHistoryWindowManager.shared.setup(with: modelContainer)

        // Setup keyboard shortcuts
        KeyboardShortcutManager.shared.onHotKeyPressed = {
            ClipboardHistoryWindowManager.shared.toggleWindow()
        }

        KeyboardShortcutManager.shared.registerHotKey()
    }
}
