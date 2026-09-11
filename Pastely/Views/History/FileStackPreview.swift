//
//  FileStackPreview.swift
//  Pastely
//

import AppKit
import SwiftUI

/// The body of a file card.
///
/// A single file looks the way it always has: its own icon, its name, its
/// size. Copy several at once and the icons fan out into a pile, because
/// the thing worth knowing at a glance is that there is more than one —
/// which a lone icon of whichever file happened to be first can't say.
struct FileStackPreview: View {
  let paths: [String]

  /// Icons and sizes come off disk, so they're read once when the card
  /// appears rather than on every redraw.
  @State private var icons: [NSImage] = []
  @State private var totalSize: String?

  /// Past three, more layers stop reading as depth and start reading as
  /// mess. The count underneath carries the real number.
  private let maxVisibleIcons = 3

  /// Names listed before the rest are summarised as "+N more".
  private let maxListedNames = 3

  private let iconSize: CGFloat = 80

  private var listsNames: Bool { paths.count > 1 }

  var body: some View {
    VStack(spacing: 8) {
      iconStack

      VStack(spacing: 2) {
        Text(nameSummary)
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(.primary)
          .lineLimit(2)
          .multilineTextAlignment(.center)

        // Kept out of the string above rather than tacked onto the end
        // of it: long filenames fill both lines on their own, and a
        // "+2 more" inside that text is the first thing truncation
        // takes. On its own line it always survives.
        if remainder > 0 {
          Text("+\(remainder) more")
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.secondary)
        }

        if let detail {
          Text(detail)
            .font(.system(size: 9))
            .foregroundStyle(.secondary)
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .padding(12)
    .task(id: paths) {
      load()
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityText)
  }

  // MARK: - Icons

  private var iconStack: some View {
    ZStack {
      // Back to front, so the first file copied ends up on top.
      ForEach(Array(icons.enumerated()).reversed(), id: \.offset) { depth, icon in
        let fan = placement(depth: depth)

        Image(nsImage: icon)
          .resizable()
          .aspectRatio(contentMode: .fit)
          .frame(width: iconSize, height: iconSize)
          .scaleEffect(fan.scale)
          .rotationEffect(.degrees(fan.angle))
          .offset(fan.offset)
      }
    }
    .frame(height: iconSize)
  }

  /// Fans the icons behind the front one out alternately to the right and
  /// to the left, at matching angle and scale, so the pile stays centred
  /// and balanced instead of leaning off one edge of the card.
  private func placement(
    depth: Int
  ) -> (angle: Double, offset: CGSize, scale: CGFloat) {
    guard depth > 0 else { return (0, .zero, 1) }

    let side: Double = depth.isMultiple(of: 2) ? -1 : 1
    let rank = Double((depth + 1) / 2)

    return (
      angle: side * 9 * rank,
      offset: CGSize(width: side * 15 * rank, height: -7 * rank),
      scale: 1 - 0.06 * rank
    )
  }

  // MARK: - Text

  /// The listed names run together, comma separated, over at most two
  /// lines. Long names will push the later ones out; the "+N more" line
  /// and the count below both stay put, so the card still says how many
  /// files it is holding.
  private var nameSummary: String {
    names.joined(separator: ", ")
  }

  private var names: [String] {
    paths
      .prefix(maxListedNames)
      .map { URL(fileURLWithPath: $0).lastPathComponent }
  }

  private var remainder: Int {
    max(0, paths.count - maxListedNames)
  }

  /// The line under the names: a lone file just shows its size, several
  /// lead with how many there are.
  private var detail: String? {
    guard paths.count > 1 else { return totalSize }

    let count = "\(paths.count) files"
    guard let totalSize else { return count }
    return "\(count) · \(totalSize)"
  }

  private var accessibilityText: String {
    guard listsNames else { return names.first ?? "File" }

    var text = "\(paths.count) files: " + names.joined(separator: ", ")
    if remainder > 0 {
      text += " and \(remainder) more"
    }
    return text
  }

  // MARK: - Loading

  private func load() {
    icons = paths.prefix(maxVisibleIcons).map {
      NSWorkspace.shared.icon(forFile: $0)
    }

    let bytes = paths.reduce(into: Int64(0)) { total, path in
      guard
        let attributes = try? FileManager.default.attributesOfItem(
          atPath: path
        ),
        let size = attributes[.size] as? Int64
      else { return }
      total += size
    }

    totalSize =
      bytes > 0
      ? ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
      : nil
  }
}
