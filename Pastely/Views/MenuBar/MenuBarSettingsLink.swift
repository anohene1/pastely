//
//  MenuBarSettingsLink.swift
//  Pastely
//

import SwiftUI

struct MenuBarSettingsLink: View {
  var body: some View {
    SettingsLink {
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
