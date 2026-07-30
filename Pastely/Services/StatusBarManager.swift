//
//  StatusBarManager.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import AppKit
import SwiftUI

final class StatusBarManager: NSObject, NSMenuDelegate {
  static let shared = StatusBarManager()

  private var statusItem: NSStatusItem?
  private var contextualMenu: NSMenu?

  func setupStatusBar() {
    statusItem = NSStatusBar.system.statusItem(
      withLength: NSStatusItem.variableLength
    )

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

  @objc private func statusBarButtonClicked(
    _ sender: NSStatusBarButton
  ) {
    guard let event = NSApp.currentEvent else { return }

    if event.type == .rightMouseUp {
      showMenu()
    } else {
      ClipboardHistoryWindowManager.shared.toggleWindow()
    }
  }

  private func showMenu() {
    let menu = NSMenu()
    menu.delegate = self

    let settingsItem = NSMenuItem()
    let settingsView = NSHostingView(
      rootView: MenuBarSettingsLink()
    )
    settingsView.frame = NSRect(
      x: 0,
      y: 0,
      width: 220,
      height: 28
    )
    settingsItem.view = settingsView
    menu.addItem(settingsItem)
    menu.addItem(.separator())

    let quitItem = NSMenuItem(
      title: "Quit Pastely",
      action: #selector(quitApp),
      keyEquivalent: "q"
    )
    quitItem.target = self
    menu.addItem(quitItem)

    contextualMenu = menu
    statusItem?.menu = menu
    statusItem?.button?.performClick(nil)
  }

  func menuDidClose(_ menu: NSMenu) {
    guard contextualMenu === menu else { return }

    statusItem?.menu = nil
    contextualMenu = nil
  }

  @objc private func quitApp() {
    NSApplication.shared.terminate(nil)
  }
}
