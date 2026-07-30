//
//  StatusBarManager.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import AppKit
import SwiftUI

final class StatusBarManager {
    static let shared = StatusBarManager()

    private var statusItem: NSStatusItem?

    func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            let menuBarIcon = NSImage(named: "MenuBarIcon")
            menuBarIcon?.isTemplate = false
            button.image = menuBarIcon
            button.imageScaling = .scaleProportionallyDown
            button.imagePosition = .imageOnly
            button.toolTip = "Pastely"
            button.action = #selector(statusBarButtonClicked(_:))
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc private func statusBarButtonClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }

        if event.type == .rightMouseUp {
            // Right click - show menu
            showMenu()
        } else {
            // Left click - toggle history window
            ClipboardHistoryWindowManager.shared.toggleWindow()
        }
    }

    private func showMenu() {
        let menu = NSMenu()

    let settingsItem = NSMenuItem()
    settingsItem.view = NSHostingView(
      rootView: MenuBarSettingsLink()
    )
    menu.addItem(settingsItem)
        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Pastely", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem?.menu = menu
        statusItem?.button?.performClick(nil)

        // Reset menu after showing to allow left-click to work again
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.statusItem?.menu = nil
        }
    }

  @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
