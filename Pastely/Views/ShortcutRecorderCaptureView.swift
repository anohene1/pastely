//
//  ShortcutRecorderCaptureView.swift
//  Pastely
//

import AppKit
import Carbon
import SwiftUI

struct ShortcutRecorderCaptureView: NSViewRepresentable {
  let isRecording: Bool
  let onCapture: (KeyboardShortcut) -> Void
  let onCancel: () -> Void
  let onInvalid: () -> Void

  func makeCoordinator() -> Coordinator {
    Coordinator(
      onCapture: onCapture,
      onCancel: onCancel,
      onInvalid: onInvalid
    )
  }

  func makeNSView(context: Context) -> NSView {
    NSView(frame: .zero)
  }

  func updateNSView(_ nsView: NSView, context: Context) {
    context.coordinator.onCapture = onCapture
    context.coordinator.onCancel = onCancel
    context.coordinator.onInvalid = onInvalid

    if isRecording {
      context.coordinator.startRecording()
    } else {
      context.coordinator.stopRecording()
    }
  }

  static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
    coordinator.stopRecording()
  }

  final class Coordinator {
    var onCapture: (KeyboardShortcut) -> Void
    var onCancel: () -> Void
    var onInvalid: () -> Void
    private var eventMonitor: Any?

    init(
      onCapture: @escaping (KeyboardShortcut) -> Void,
      onCancel: @escaping () -> Void,
      onInvalid: @escaping () -> Void
    ) {
      self.onCapture = onCapture
      self.onCancel = onCancel
      self.onInvalid = onInvalid
    }

    func startRecording() {
      guard eventMonitor == nil else { return }

      eventMonitor = NSEvent.addLocalMonitorForEvents(
        matching: .keyDown
      ) { [weak self] event in
        self?.handle(event)
        return nil
      }
    }

    func stopRecording() {
      guard let eventMonitor else { return }
      NSEvent.removeMonitor(eventMonitor)
      self.eventMonitor = nil
    }

    private func handle(_ event: NSEvent) {
      if event.keyCode == UInt16(kVK_Escape) {
        stopRecording()
        onCancel()
        return
      }

      let modifiers = carbonModifiers(from: event.modifierFlags)
      guard modifiers != 0 else {
        onInvalid()
        return
      }

      let shortcut = KeyboardShortcut(
        keyCode: UInt32(event.keyCode),
        modifiers: modifiers,
        keyLabel: keyLabel(for: event)
      )

      stopRecording()
      onCapture(shortcut)
    }

    private func carbonModifiers(
      from flags: NSEvent.ModifierFlags
    ) -> UInt32 {
      let deviceIndependentFlags = flags.intersection(
        .deviceIndependentFlagsMask
      )
      var modifiers: UInt32 = 0

      if deviceIndependentFlags.contains(.command) {
        modifiers |= UInt32(cmdKey)
      }
      if deviceIndependentFlags.contains(.shift) {
        modifiers |= UInt32(shiftKey)
      }
      if deviceIndependentFlags.contains(.option) {
        modifiers |= UInt32(optionKey)
      }
      if deviceIndependentFlags.contains(.control) {
        modifiers |= UInt32(controlKey)
      }

      return modifiers
    }

    private func keyLabel(for event: NSEvent) -> String {
      if let functionKey = functionKeyLabel(for: Int(event.keyCode)) {
        return functionKey
      }

      switch Int(event.keyCode) {
      case kVK_Return: return "↩"
      case kVK_Tab: return "⇥"
      case kVK_Space: return "Space"
      case kVK_Delete: return "⌫"
      case kVK_ForwardDelete: return "⌦"
      case kVK_Home: return "↖"
      case kVK_End: return "↘"
      case kVK_PageUp: return "⇞"
      case kVK_PageDown: return "⇟"
      case kVK_LeftArrow: return "←"
      case kVK_RightArrow: return "→"
      case kVK_UpArrow: return "↑"
      case kVK_DownArrow: return "↓"
      default:
        return event.charactersIgnoringModifiers?
          .uppercased()
          .trimmingCharacters(in: .whitespacesAndNewlines)
          .nonEmpty ?? "Key \(event.keyCode)"
      }
    }

    private func functionKeyLabel(for keyCode: Int) -> String? {
      let functionKeys = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4",
        kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8",
        kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11",
        kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14",
        kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17",
        kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
      ]
      return functionKeys[keyCode]
    }
  }
}

extension String {
  fileprivate var nonEmpty: String? {
    isEmpty ? nil : self
  }
}
