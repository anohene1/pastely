//
//  KeyboardShortcutManager.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import Foundation
import Carbon
import AppKit
import OSLog

class KeyboardShortcutManager {
    static let shared = KeyboardShortcutManager()

    private var eventHotKey: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var lifecycleObservers: [NSObjectProtocol] = []
    private var hasRequestedAccessibilityPermission = false
    private let hotKeyID = EventHotKeyID(signature: OSType(0x50415354), id: 1) // 'PAST' in hex

    // Default: Cmd+Shift+V
    private let defaultKeyCode: UInt32 = 9  // V key
    private let defaultModifiers: UInt32 = UInt32(cmdKey | shiftKey)

    var onHotKeyPressed: (() -> Void)?

    private init() {
        observeSystemLifecycle()
    }

    func registerHotKey() {
        // Carbon hot keys do not require Accessibility permission. Paste
        // simulation does, so request it without blocking shortcut setup.
        if !AXIsProcessTrusted(), !hasRequestedAccessibilityPermission {
            hasRequestedAccessibilityPermission = true
            requestAccessibilityPermissions()
        }

        unregisterHotKey()

        // Register the hot key
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))

        let eventHandlerCallback: EventHandlerUPP = { (nextHandler, theEvent, userData) -> OSStatus in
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
            defaultKeyCode,
            defaultModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &eventHotKey
        )

        if handlerStatus != noErr || hotKeyStatus != noErr {
            AppLogger.lifecycle.error(
                "Failed to register global shortcut. Handler status: \(handlerStatus), hot key status: \(hotKeyStatus)"
            )
        }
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
            alert.informativeText = "Pastely needs Accessibility permission to paste selected clipboard items into other apps. Please grant permission in System Settings > Privacy & Security > Accessibility."
            alert.alertStyle = .informational
            alert.addButton(withTitle: "Open System Settings")
            alert.addButton(withTitle: "Cancel")

            let response = alert.runModal()
            if response == .alertFirstButtonReturn {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }

    private func observeSystemLifecycle() {
        let center = NSWorkspace.shared.notificationCenter
        let notifications: [Notification.Name] = [
            NSWorkspace.didWakeNotification,
            NSWorkspace.sessionDidBecomeActiveNotification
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
