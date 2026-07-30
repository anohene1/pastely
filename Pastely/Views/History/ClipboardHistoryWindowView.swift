//
//  ClipboardHistoryWindowView.swift
//  Pastely
//

import AppKit
import SwiftUI

struct ClipboardHistoryWindowView: NSViewRepresentable {
  let onEscape: () -> Void

  func makeNSView(context: Context) -> KeyEventHandlingView {
    let view = KeyEventHandlingView()
    view.onEscape = onEscape
    return view
  }

  func updateNSView(
    _ nsView: KeyEventHandlingView,
    context: Context
  ) {
    nsView.onEscape = onEscape
  }
}

final class KeyEventHandlingView: NSView {
  var onEscape: (() -> Void)?

  override var acceptsFirstResponder: Bool { true }

  override func keyDown(with event: NSEvent) {
    if event.keyCode == 53 {
      onEscape?()
    } else {
      super.keyDown(with: event)
    }
  }
}
