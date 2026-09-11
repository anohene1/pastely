//
//  MarqueeText.swift
//  Pastely
//

import SwiftUI

/// A single line of text that fades out where it overflows, and scrolls
/// itself into view while the card it sits on is hovered or keyboard
/// selected.
///
/// Text that fits is rendered plainly — no mask, no animation — so the
/// marquee only ever costs something when there is genuinely more string
/// than room.
struct MarqueeText: View {
  let text: String
  var font: Font = .system(size: 10)

  /// Card-level attention: hovered, or the keyboard selection.
  var isActive: Bool = false

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  @State private var textWidth: CGFloat = 0
  @State private var containerWidth: CGFloat = 0

  /// Points per second. Deriving the duration from the distance keeps a
  /// long URL and a short one scrolling at the same apparent speed —
  /// slow enough to read a path, quick enough to finish inside the time
  /// someone actually rests on a card.
  private let speed: CGFloat = 50

  /// Breathing room before the turn, so the tail doesn't sit flush
  /// against the fade when the animation reaches its end.
  private let tailPadding: CGFloat = 6

  /// Width of the edge fades.
  private let fadeWidth: CGFloat = 12

  var body: some View {
    // An invisible, truncating copy of the string sets the line's height
    // and takes whatever width the card offers. The visible copy rides
    // above it at its full natural width, free to overflow and be
    // clipped. Keeping the two apart is what stops the long string's
    // intrinsic width from propagating up and stretching the card.
    Text(text)
      .font(font)
      .lineLimit(1)
      .hidden()
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(widthReader(ContainerWidthKey.self))
      .overlay(alignment: .leading) {
        Text(text)
          .font(font)
          .lineLimit(1)
          .fixedSize(horizontal: true, vertical: false)
          .background(widthReader(TextWidthKey.self))
          .offset(x: targetOffset)
      }
      .clipped()
      .mask(fadeMask)
      .animation(motion, value: targetOffset)
      .onPreferenceChange(TextWidthKey.self) { textWidth = $0 }
      .onPreferenceChange(ContainerWidthKey.self) { containerWidth = $0 }
      // Two copies of the same string are on screen; VoiceOver should
      // hear it once, in full, however much of it is visible.
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(text)
  }

  // MARK: - Geometry

  private func widthReader<Key: PreferenceKey>(
    _ key: Key.Type
  ) -> some View where Key.Value == CGFloat {
    GeometryReader { proxy in
      Color.clear.preference(key: key, value: proxy.size.width)
    }
  }

  /// How much string is hidden past the right edge. The 1pt slack keeps
  /// sub-pixel rounding from reading as an overflow.
  private var overflow: CGFloat {
    guard textWidth > 0, containerWidth > 0 else { return 0 }
    return max(0, textWidth - containerWidth)
  }

  private var overflows: Bool { overflow > 1 }

  private var scrolls: Bool { overflows && isActive && !reduceMotion }

  private var targetOffset: CGFloat {
    scrolls ? -(overflow + tailPadding) : 0
  }

  // MARK: - Motion

  /// While scrolling, a repeating linear sweep that auto-reverses, so the
  /// text walks back to its start instead of jump-cutting. The delay sits
  /// inside the repeated unit, which gives a readable pause at each end.
  ///
  /// While idle, a short ease home — and crucially a *non*-repeating
  /// animation, which is what replaces the forever-repeating one when the
  /// pointer leaves.
  private var motion: Animation {
    guard scrolls else { return .easeOut(duration: 0.2) }

    let duration = Double(overflow + tailPadding) / Double(speed)
    return .linear(duration: max(duration, 0.3))
      .delay(0.6)
      .repeatForever(autoreverses: true)
  }

  /// Fades the overflowing edge rather than letting SwiftUI truncate with
  /// an ellipsis. The leading edge only fades once the text is actually
  /// travelling, so idle text still starts hard against the left margin.
  private var fadeMask: some View {
    GeometryReader { proxy in
      let width = max(proxy.size.width, 1)
      let fade = overflows ? min(fadeWidth / width, 0.4) : 0
      let lead = scrolls ? fade : 0

      LinearGradient(
        stops: [
          .init(color: .clear, location: 0),
          .init(color: .black, location: lead),
          .init(color: .black, location: 1 - fade),
          .init(color: .clear, location: 1),
        ],
        startPoint: .leading,
        endPoint: .trailing
      )
    }
  }
}

// MARK: - Preference keys

private struct TextWidthKey: PreferenceKey {
  static var defaultValue: CGFloat = 0
  static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
    value = max(value, nextValue())
  }
}

private struct ContainerWidthKey: PreferenceKey {
  static var defaultValue: CGFloat = 0
  static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
    value = max(value, nextValue())
  }
}
