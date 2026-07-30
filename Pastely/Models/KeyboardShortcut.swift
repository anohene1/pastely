//
//  KeyboardShortcut.swift
//  Pastely
//

import Carbon

struct KeyboardShortcut: Equatable {
  static let defaultHistoryShortcut = KeyboardShortcut(
    keyCode: 9,
    modifiers: UInt32(cmdKey | shiftKey),
    keyLabel: "V"
  )

  let keyCode: UInt32
  let modifiers: UInt32
  let keyLabel: String

  var displayName: String {
    var components: [String] = []

    if modifiers & UInt32(controlKey) != 0 {
      components.append("⌃")
    }
    if modifiers & UInt32(optionKey) != 0 {
      components.append("⌥")
    }
    if modifiers & UInt32(shiftKey) != 0 {
      components.append("⇧")
    }
    if modifiers & UInt32(cmdKey) != 0 {
      components.append("⌘")
    }
    components.append(keyLabel)

    return components.joined()
  }
}
