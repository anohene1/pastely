//
//  SettingsSliderRow.swift
//  Pastely
//

import SwiftUI

struct SettingsSliderRow: View {
  let title: String
  let value: String
  let range: ClosedRange<Double>
  let step: Double
  @Binding var selection: Double

  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Text(title)
        Spacer()
        Text(value)
          .foregroundStyle(.secondary)
          .monospacedDigit()
      }

      Slider(value: $selection, in: range, step: step)
    }
  }
}
