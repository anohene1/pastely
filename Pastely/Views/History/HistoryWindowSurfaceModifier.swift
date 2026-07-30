//
//  HistoryWindowSurfaceModifier.swift
//  Pastely
//

import SwiftUI

struct HistoryWindowSurfaceModifier: ViewModifier {
  let isNotificationCenterStyle: Bool

  @ViewBuilder
  func body(content: Content) -> some View {
    if isNotificationCenterStyle {
      content
        .background(Color.clear)
    } else {
      content
        .compatibilityGlassEffect(cornerRadius: 24)
        .clipShape(
          RoundedRectangle(
            cornerRadius: 24,
            style: .continuous
          )
        )
    }
  }
}

extension View {
  @ViewBuilder
  func compatibilityGlassEffect(cornerRadius: CGFloat) -> some View {
    if #available(macOS 26.0, *) {
      glassEffect(in: .rect(cornerRadius: cornerRadius))
    } else {
      background(
        VisualEffectView(
          material: .hudWindow,
          blendingMode: .behindWindow
        )
      )
    }
  }
}
