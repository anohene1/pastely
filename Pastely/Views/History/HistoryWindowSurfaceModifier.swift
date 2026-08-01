//
//  HistoryWindowSurfaceModifier.swift
//  Pastely
//

import SwiftUI

struct HistoryWindowSurfaceModifier: ViewModifier {
  let isNotificationCenterStyle: Bool

  @AppStorage(AppPreferenceKey.containedUsesGlass)
  private var containedUsesGlass = false

  @ViewBuilder
  func body(content: Content) -> some View {
    if isNotificationCenterStyle {
      content
        .background(Color.clear)
    } else if #available(macOS 26.0, *) {
      // Two glass variants: .clear is the opt-in — genuinely
      // transparent, but with no dark shade in dark mode. .regular is
      // the standard material the panel has always had on this OS:
      // shaded in dark mode, near-opaque white in light mode.
      if containedUsesGlass {
        content
          .glassEffect(.clear, in: .rect(cornerRadius: 24))
          .clipShape(
            RoundedRectangle(
              cornerRadius: 24,
              style: .continuous
            )
          )
      } else {
        content
          .glassEffect(in: .rect(cornerRadius: 24))
          .clipShape(
            RoundedRectangle(
              cornerRadius: 24,
              style: .continuous
            )
          )
      }
    } else {
      content
        .background(
          VisualEffectView(
            material: .hudWindow,
            blendingMode: .behindWindow
          )
        )
        .clipShape(
          RoundedRectangle(
            cornerRadius: 24,
            style: .continuous
          )
        )
    }
  }
}
