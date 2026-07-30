//
//  SettingsWindowConfigurator.swift
//  Pastely
//

import AppKit
import SwiftUI

struct SettingsWindowConfigurator: NSViewRepresentable {
  func makeNSView(context: Context) -> SettingsWindowConfigurationView {
    SettingsWindowConfigurationView()
  }

  func updateNSView(
    _ nsView: SettingsWindowConfigurationView,
    context: Context
  ) {
    nsView.configureWindow()
  }
}

final class SettingsWindowConfigurationView: NSView {
  private var windowUpdateObserver: NSObjectProtocol?

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()

    if let windowUpdateObserver {
      NotificationCenter.default.removeObserver(windowUpdateObserver)
    }

    windowUpdateObserver = window.map { window in
      NotificationCenter.default.addObserver(
        forName: NSWindow.didUpdateNotification,
        object: window,
        queue: .main
      ) { [weak self] _ in
        self?.removeSidebarToolbarItems()
      }
    }

    DispatchQueue.main.async { [weak self] in
      self?.configureWindow()
    }

    // SwiftUI can finish constructing the toolbar after the view attaches.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
      self?.removeSidebarToolbarItems()
    }
  }

  deinit {
    if let windowUpdateObserver {
      NotificationCenter.default.removeObserver(windowUpdateObserver)
    }
  }

  func configureWindow() {
    guard let window else { return }

    removeSidebarToolbarItems()
    window.level = .normal
    window.hidesOnDeactivate = false

    NSApp.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
  }

  private func removeSidebarToolbarItems() {
    guard let toolbar = window?.toolbar else { return }

    for index in toolbar.items.indices.reversed() {
      let item = toolbar.items[index]
      let searchableText = [
        item.itemIdentifier.rawValue,
        item.label,
        item.paletteLabel,
        item.toolTip ?? "",
        item.action.map(NSStringFromSelector) ?? "",
      ]
      .joined(separator: " ")
      .lowercased()

      if searchableText.contains("sidebar"),
        !searchableText.contains("trackingseparator")
      {
        toolbar.removeItem(at: index)
      }
    }
  }
}
