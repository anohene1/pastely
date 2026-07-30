//
//  KeyboardNavigationView.swift
//  Pastely
//

import AppKit
import SwiftUI

struct KeyboardNavigationView: NSViewRepresentable {
  @Binding var selectedIndex: Int
  let itemCount: Int
  @Binding var searchText: String
  let onEnter: () -> Void
  let onEscape: () -> Void

  func makeCoordinator() -> Coordinator {
    Coordinator(self)
  }

  func makeNSView(context: Context) -> KeyboardHandlingView {
    let view = KeyboardHandlingView()
    view.coordinator = context.coordinator

    context.coordinator.windowShowObserver =
      NotificationCenter.default.addObserver(
        forName: .clipboardHistoryWindowDidShow,
        object: nil,
        queue: .main
      ) { [weak view] _ in
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
          guard let view else { return }
          view.window?.makeFirstResponder(view)
        }
      }

    return view
  }

  func updateNSView(
    _ nsView: KeyboardHandlingView,
    context: Context
  ) {
    context.coordinator.parent = self
  }

  static func dismantleNSView(
    _ nsView: KeyboardHandlingView,
    coordinator: Coordinator
  ) {
    if let observer = coordinator.windowShowObserver {
      NotificationCenter.default.removeObserver(observer)
      coordinator.windowShowObserver = nil
    }
    nsView.coordinator = nil
  }

  final class Coordinator {
    var parent: KeyboardNavigationView
    var windowShowObserver: NSObjectProtocol?

    init(_ parent: KeyboardNavigationView) {
      self.parent = parent
    }

    func navigateLeft() {
      if parent.selectedIndex > 0 {
        parent.selectedIndex -= 1
      }
    }

    func navigateRight() {
      if parent.selectedIndex < parent.itemCount - 1 {
        parent.selectedIndex += 1
      }
    }

    func handleEnter() {
      parent.onEnter()
    }

    func handleEscape() {
      parent.onEscape()
    }

    func handleCharacter(_ character: String) {
      parent.searchText += character
    }

    func handleBackspace() {
      if !parent.searchText.isEmpty {
        parent.searchText.removeLast()
      }
    }
  }
}

final class KeyboardHandlingView: NSView {
  weak var coordinator: KeyboardNavigationView.Coordinator?

  override var acceptsFirstResponder: Bool { true }

  override func keyDown(with event: NSEvent) {
    switch event.keyCode {
    case 123, 126:
      coordinator?.navigateLeft()
    case 124, 125:
      coordinator?.navigateRight()
    case 36:
      coordinator?.handleEnter()
    case 53:
      coordinator?.handleEscape()
    case 51:
      coordinator?.handleBackspace()
      focusTextField()
    default:
      handleSearchInput(event)
    }
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()

    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      window?.makeFirstResponder(self)
    }
  }

  private func handleSearchInput(_ event: NSEvent) {
    guard let characters = event.characters, !characters.isEmpty else {
      super.keyDown(with: event)
      return
    }

    let modifiers = event.modifierFlags.intersection(
      .deviceIndependentFlagsMask
    )
    let hasCommandOrControl =
      modifiers.contains(.command) || modifiers.contains(.control)

    guard !hasCommandOrControl else {
      super.keyDown(with: event)
      return
    }

    coordinator?.handleCharacter(characters)
    focusTextField()
  }

  private func focusTextField() {
    findTextField(in: window?.contentView)?.becomeFirstResponder()
  }

  private func findTextField(in view: NSView?) -> NSTextField? {
    guard let view else { return nil }

    if let textField = view as? NSTextField {
      return textField
    }

    for subview in view.subviews {
      if let found = findTextField(in: subview) {
        return found
      }
    }

    return nil
  }
}
