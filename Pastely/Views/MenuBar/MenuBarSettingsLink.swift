//
//  MenuBarSettingsLink.swift
//  Pastely
//

import AppKit
import SwiftUI

struct MenuBarSettingsLink: View {
  @Environment(\.openWindow) private var openWindow

  var body: some View {
    Button {
      NSApp.activate(ignoringOtherApps: true)
      openWindow(id: PastelyApp.settingsWindowID)
    } label: {
      HStack(spacing: 8) {
        Text("Settings…")

        Spacer()

        Text("⌘,")
          .foregroundStyle(.secondary)
      }
      .padding(.horizontal, 12)
      .frame(width: 220, height: 28)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }
}
