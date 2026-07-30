//
//  KeyboardShortcutManager.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import AppKit
import Carbon
import Foundation
import OSLog

final class KeyboardShortcutManager {
  static let shared = KeyboardShortcutManager()

  private var eventHotKey: EventHotKeyRef?
  private var eventHandler: EventHandlerRef?
  private var lifecycleObservers: [NSObjectProtocol] = []
  private var hasRequestedAccessibilityPermission = false
  private let hotKeyID = EventHotKeyID(signature: OSType(0x5041_5354), id: 1)  // 'PAST' in hex

  private(set) var currentShortcut: KeyboardShortcut?

  var onHotKeyPressed: (() -> Void)?

  private init() {
    observeSystemLifecycle()
  }

  @discardableResult
  func registerHotKey() -> Bool {
    // Carbon hot keys do not require Accessibility permission. Paste
    // simulation does, so request it without blocking shortcut setup.
    if !AXIsProcessTrusted(), !hasRequestedAccessibilityPermission {
      hasRequestedAccessibilityPermission = true
      requestAccessibilityPermissions()
    }

    return installHotKey(AppPreferences.historyShortcut())
  }

  @discardableResult
  func updateShortcut(_ shortcut: KeyboardShortcut) -> Bool {
    let previousShortcut =
      currentShortcut ?? AppPreferences.historyShortcut()

    guard installHotKey(shortcut) else {
      _ = installHotKey(previousShortcut)
      return false
    }

    AppPreferences.setHistoryShortcut(shortcut)
    return true
  }

  private func installHotKey(_ shortcut: KeyboardShortcut) -> Bool {
    unregisterHotKey()

    var eventType = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard),
      eventKind: UInt32(kEventHotKeyPressed)
    )

    let eventHandlerCallback: EventHandlerUPP = {
      _, _, userData -> OSStatus in
      guard let userData = userData else { return noErr }

      let manager = Unmanaged<KeyboardShortcutManager>.fromOpaque(userData).takeUnretainedValue()
      manager.handleHotKey()

      return noErr
    }

    let handlerStatus = InstallEventHandler(
      GetApplicationEventTarget(),
      eventHandlerCallback,
      1,
      &eventType,
      Unmanaged.passUnretained(self).toOpaque(),
      &eventHandler
    )

    let hotKeyStatus = RegisterEventHotKey(
      shortcut.keyCode,
      shortcut.modifiers,
      hotKeyID,
      GetApplicationEventTarget(),
      0,
      &eventHotKey
    )

    if handlerStatus != noErr || hotKeyStatus != noErr {
      AppLogger.lifecycle.error(
        "Failed to register global shortcut. Handler status: \(handlerStatus), hot key status: \(hotKeyStatus)"
      )
      unregisterHotKey()
      return false
    }

    currentShortcut = shortcut
    return true
  }

  func unregisterHotKey() {
    if let eventHotKey = eventHotKey {
      UnregisterEventHotKey(eventHotKey)
      self.eventHotKey = nil
    }

    if let eventHandler = eventHandler {
      RemoveEventHandler(eventHandler)
      self.eventHandler = nil
    }

    currentShortcut = nil
  }

  private func handleHotKey() {
    DispatchQueue.main.async { [weak self] in
      self?.onHotKeyPressed?()
    }
  }

  private func requestAccessibilityPermissions() {
    let options: NSDictionary = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true]
    AXIsProcessTrustedWithOptions(options)

    // Show alert to user
    DispatchQueue.main.async {
      let alert = NSAlert()
      alert.messageText = "Accessibility Permission Required"
      alert.informativeText = """
        Pastely needs Accessibility permission to paste selected clipboard \
        items into other apps. Please grant permission in System Settings > \
        Privacy & Security > Accessibility.
        """
      alert.alertStyle = .informational
      alert.addButton(withTitle: "Open System Settings")
      alert.addButton(withTitle: "Cancel")

      let response = alert.runModal()
      if response == .alertFirstButtonReturn {
        if let url = URL(
          string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        {
          NSWorkspace.shared.open(url)
        }
      }
    }
  }

  private func observeSystemLifecycle() {
    let center = NSWorkspace.shared.notificationCenter
    let notifications: [Notification.Name] = [
      NSWorkspace.didWakeNotification,
      NSWorkspace.sessionDidBecomeActiveNotification,
    ]

    lifecycleObservers = notifications.map { name in
      center.addObserver(
        forName: name,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        self?.registerHotKey()
        ClipboardHistoryWindowManager.shared
          .recoverAfterSystemEvent()
      }
    }
  }

  deinit {
    let center = NSWorkspace.shared.notificationCenter
    lifecycleObservers.forEach(center.removeObserver)
    unregisterHotKey()
  }
}
