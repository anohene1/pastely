//
//  KeyboardShortcutManager.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import Foundation
import Carbon
import AppKit

class KeyboardShortcutManager {
    static let shared = KeyboardShortcutManager()

    private var eventHotKey: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private let hotKeyID = EventHotKeyID(signature: OSType(0x50415354), id: 1) // 'PAST' in hex

    // Default: Cmd+Shift+V
    private let defaultKeyCode: UInt32 = 9  // V key
    private let defaultModifiers: UInt32 = UInt32(cmdKey | shiftKey)

    var onHotKeyPressed: (() -> Void)?

    private init() {}

    func registerHotKey() {
        // Check for accessibility permissions
        if !AXIsProcessTrusted() {
            requestAccessibilityPermissions()
            return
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

        InstallEventHandler(
            GetApplicationEventTarget(),
            eventHandlerCallback,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )

        RegisterEventHotKey(
            defaultKeyCode,
            defaultModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &eventHotKey
        )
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
            alert.informativeText = "Pastely needs accessibility permissions to register global keyboard shortcuts. Please grant permission in System Settings > Privacy & Security > Accessibility."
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

    deinit {
        unregisterHotKey()
    }
}
