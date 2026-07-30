//
//  VisualOptionButton.swift
//  Pastely
//

import SwiftUI

struct VisualOptionButton<Preview: View>: View {
  let title: String
  let isSelected: Bool
  let action: () -> Void
  @ViewBuilder let preview: Preview

  init(
    title: String,
    isSelected: Bool,
    action: @escaping () -> Void,
    @ViewBuilder preview: () -> Preview
  ) {
    self.title = title
    self.isSelected = isSelected
    self.action = action
    self.preview = preview()
  }

  var body: some View {
    Button(action: action) {
      VStack(spacing: 7) {
        ZStack {
          preview
            .padding(5)
        }
        .frame(height: 100)
        .background(
          Color.primary.opacity(0.035),
          in: RoundedRectangle(cornerRadius: 11, style: .continuous)
        )
        .overlay {
          RoundedRectangle(cornerRadius: 11, style: .continuous)
            .stroke(
              isSelected
                ? Color.accentColor
                : Color.primary.opacity(0.08),
              lineWidth: isSelected ? 3 : 1
            )
        }

        Text(title)
          .font(
            .callout.weight(
              isSelected ? .semibold : .regular
            )
          )
          .foregroundStyle(isSelected ? .primary : .secondary)
          .lineLimit(1)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityValue(isSelected ? "Selected" : "Not selected")
  }
}
