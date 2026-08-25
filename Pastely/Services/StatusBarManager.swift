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

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(refreshMenuBarIcon),
      name: .updateAvailabilityDidChange,
      object: nil
    )

    if let button = statusItem?.button {
      button.image = menuBarIcon()
      button.imageScaling = .scaleProportionallyDown
      button.imagePosition = .imageOnly
      button.toolTip = "Pastely"
      button.action = #selector(statusBarButtonClicked(_:))
      button.target = self
      button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }
  }

  /// Dots the icon when an update is waiting, so the menu is worth opening.
  /// Drawn rather than shipped as a second asset so it tracks any future
  /// change to the icon itself.
  private func menuBarIcon() -> NSImage? {
    guard let base = NSImage(named: "MenuBarIcon") else { return nil }
    base.isTemplate = false

    guard UpdaterService.shared.updateIsAvailable else { return base }

    let size = base.size
    let badged = NSImage(size: size)
    badged.lockFocus()
    base.draw(in: NSRect(origin: .zero, size: size))

    let diameter = max(4, size.width * 0.30)
    let dot = NSRect(
      x: size.width - diameter,
      y: size.height - diameter,
      width: diameter,
      height: diameter
    )
    NSColor.systemBlue.setFill()
    NSBezierPath(ovalIn: dot).fill()
    badged.unlockFocus()

    return badged
  }

  @objc private func refreshMenuBarIcon() {
    statusItem?.button?.image = menuBarIcon()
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

    let updateItem: NSMenuItem
    if let version = UpdaterService.shared.availableVersion {
      updateItem = NSMenuItem(
        title: "Download Pastely \(version)…",
        action: #selector(openDownloadPage),
        keyEquivalent: ""
      )
    } else {
      updateItem = NSMenuItem(
        title: "Check for Updates…",
        action: #selector(checkForUpdates),
        keyEquivalent: ""
      )
    }
    updateItem.target = self
    menu.addItem(updateItem)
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

  @objc private func checkForUpdates() {
    UpdaterService.shared.check(userInitiated: true)
  }

  @objc private func openDownloadPage() {
    UpdaterService.shared.openDownloadPage()
  }

  @objc private func quitApp() {
    NSApplication.shared.terminate(nil)
  }
}
