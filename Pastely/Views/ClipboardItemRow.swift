//
//  ClipboardItemRow.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import AppKit
import SwiftUI

// MARK: - Paste-Style Card
struct ClipboardItemCard: View {
  let item: ClipboardItem
  let isSelected: Bool
  let onTap: () -> Void
  let onDelete: () -> Void
  let cardWidth: CGFloat

  @State private var isHovered = false
  @State private var extractedColor: Color?
  @State private var urlHasPreviewImage = false

  @AppStorage(AppPreferenceKey.translucentCards)
  private var translucentCards = true

  // Constants
  private let cornerRadius: CGFloat = 16
  private let cardHeight: CGFloat = 220
  private let headerHeight: CGFloat = 44

  init(
    item: ClipboardItem,
    isSelected: Bool,
    onTap: @escaping () -> Void,
    onDelete: @escaping () -> Void,
    cardWidth: CGFloat = 240
  ) {
    self.item = item
    self.isSelected = isSelected
    self.onTap = onTap
    self.onDelete = onDelete
    self.cardWidth = cardWidth
  }

  var body: some View {
    previewCard
  }

  private var previewCard: some View {
    VStack(spacing: 0) {
      // MARK: Header
      HStack(alignment: .top) {
        VStack(alignment: .leading, spacing: 2) {
          Text(detectedColor != nil ? "Color" : item.contentType.displayName)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(.white)

          Text(item.timestamp.timeAgoString())
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.white.opacity(0.8))
        }

        Spacer()

        // App Icon or Type Icon
        ZStack {
          if let appIcon = getAppIcon() {
            Image(nsImage: appIcon)
              .resizable()
              .aspectRatio(contentMode: .fit)
          } else {
            Image(systemName: item.contentType.iconName)
              .font(.system(size: 20))
              .foregroundStyle(.white)
          }
        }
        .frame(width: 32, height: 32)
        .background(
          RoundedRectangle(cornerRadius: 8)
            .fill(.white.opacity(0.2))
        )
      }
      .padding(12)
      .frame(height: headerHeight)
      .background(extractedColor ?? typeColor)

      // MARK: Content Body
      ZStack {
        Color(nsColor: .controlBackgroundColor)
          .opacity(isTranslucent ? 0.72 : 1)

        contentPreview

        // A pool of the card's own background in the bottom-right
        // corner, under the metadata. Its frame matches the gradient's
        // radius, so it finishes fading exactly at its own edges and
        // nothing cuts it flat.
        if metadataText != nil {
          metadataScrim
            .frame(width: scrimWidth, height: scrimHeight)
            .frame(
              maxWidth: .infinity,
              maxHeight: .infinity,
              alignment: .bottomTrailing
            )
            .allowsHitTesting(false)
        }

        // Footer Overlay (Metadata)
        if footerText != nil || metadataText != nil {
          VStack {
            Spacer()
            HStack {
              if let metadata = footerText {
                Text(metadata)
                  .font(.system(size: 10))
                  .foregroundStyle(.secondary)
                  .lineLimit(1)
              }
              Spacer()
              if let extra = metadataText {
                Text(extra)
                  .font(.system(size: 10))
                  .foregroundStyle(.secondary)
              }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
          }
        }
      }
      .frame(width: cardWidth, height: cardHeight - headerHeight)
    }
    .frame(width: cardWidth, height: cardHeight)
    .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    .shadow(
      color: .black.opacity(0.1),
      radius: 8,
      x: 0,
      y: 4
    )
    // Selection Border
    .overlay(
      RoundedRectangle(cornerRadius: cornerRadius)
        .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 3)
    )
    .scaleEffect(isHovered ? 1.02 : 1.0)
    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isHovered)
    .onHover { hovering in
      isHovered = hovering
    }
    .onTapGesture {
      onTap()
    }
    .contextMenu {
      Button("Copy") {
        onTap()
      }
      Button("Delete", role: .destructive) {
        onDelete()
      }
    }
    .onAppear {
      extractColor()
    }
  }

  private func extractColor() {
    guard let bundleIdentifier = item.sourceAppBundleID else { return }

    let cache = SourceApplicationPresentationCache.shared
    if let cachedColor = cache.dominantColor(
      for: bundleIdentifier
    ) {
      extractedColor = cachedColor
      return
    }

    if let appIcon = cache.icon(for: bundleIdentifier) {
      DispatchQueue.global(qos: .userInitiated).async {
        let color = ImageColorExtractor.dominantColor(from: appIcon)
        DispatchQueue.main.async {
          if let color {
            cache.storeDominantColor(
              color,
              for: bundleIdentifier
            )
          }
          self.extractedColor = color
        }
      }
    }
  }

  // MARK: - Helpers

  /// When enabled, cards pick up a little of what's behind them — the
  /// desktop in ambient, the panel material in contained — except where
  /// the content itself is the visual: colours, images, and link
  /// previews that came back with artwork stay solid.
  private var isTranslucent: Bool {
    guard translucentCards else { return false }

    if detectedColor != nil { return false }

    switch item.contentType {
    case .image, .color:
      return false
    case .url:
      return !urlHasPreviewImage
    default:
      return true
    }
  }

  private var detectedColor: NSColor? {
    if let color = item.color {
      return color
    }
    if let text = item.textContent {
      return ColorParser.parse(text: text)
    }
    return nil
  }

  private var typeColor: Color {
    if let color = detectedColor {
      return Color(nsColor: color)
    }

    switch item.contentType {
    case .text, .rtf, .html:
      return Color(red: 1.0, green: 0.75, blue: 0.0)  // Amber/Yellow
    case .image:
      return Color(red: 1.0, green: 0.2, blue: 0.4)  // Pink/Red
    case .fileURL:
      return Color(red: 0.0, green: 0.6, blue: 1.0)  // Blue
    case .url:
      return Color(red: 0.2, green: 0.6, blue: 1.0)  // Light Blue
    case .color:
      return Color(red: 0.6, green: 0.2, blue: 0.8)  // Purple
    case .pdf:
      return Color(red: 0.9, green: 0.2, blue: 0.2)  // Red
    case .multiple:
      return Color(red: 0.4, green: 0.4, blue: 0.9)  // Indigo
    case .unknown:
      return Color.gray
    }
  }

  private var footerText: String? {
    switch item.contentType {
    // case .url:
    //     return item.urlString
    case .text, .rtf, .html, .url:
      // For text, maybe show first few words or nothing if preview is enough
      return nil
    default:
      return nil
    }
  }

  /// The box the corner blob is drawn in. Wider than it is tall, so the
  /// pool spreads along the bottom edge rather than climbing the card.
  private let scrimWidth: CGFloat = 100
  private let scrimHeight: CGFloat = 50

  /// A soft pool of the card's own background, deepest in the card's
  /// bottom-right corner and dissolving up and to the left, so the
  /// metadata reads against whatever content runs beneath it.
  ///
  /// Elliptical rather than radial: an ellipse takes its two radii from
  /// the box's width and height independently, so the blob can be short
  /// and wide while still reaching full transparency exactly at the
  /// box's left and top edges. A circle would have to slice through one
  /// of those edges while still opaque — which is what turns a soft
  /// glow into a hard rectangle.
  ///
  /// Keyed to `controlBackgroundColor` rather than black: the metadata
  /// uses adaptive text, so the blob has to darken in dark mode and
  /// lighten in light mode to push contrast the same way in both.
  private var metadataScrim: some View {
    let base = Color(nsColor: .controlBackgroundColor)
    return EllipticalGradient(
      stops: [
        .init(color: base.opacity(0.8), location: 0),
        .init(color: base.opacity(0.6), location: 0.3),
        .init(color: base.opacity(0.3), location: 0.62),
        .init(color: base.opacity(0), location: 1),
      ],
      center: .bottomTrailing,
      startRadiusFraction: 0,
      endRadiusFraction: 1
    )
  }

  private var metadataText: String? {
    switch item.contentType {
    case .text, .rtf, .html:
      if let text = item.textContent {
        return "\(text.count) chars"
      }
    case .image:
      if let imgData = item.imageData {
        let sizeKB = Double(imgData.count) / 1024.0
        return String(format: "%.0f KB", sizeKB)
      }
    default: break
    }
    return nil
  }

  private func getAppIcon() -> NSImage? {
    guard let bundleID = item.sourceAppBundleID else { return nil }
    return SourceApplicationPresentationCache.shared.icon(
      for: bundleID
    )
  }

  // MARK: - Content Previews

  @ViewBuilder
  private var contentPreview: some View {
    // Priority: Check if it's a detected color first
    if let color = detectedColor {
      ZStack {
        Color(nsColor: color)

        // Hex code in middle
        if let text = item.textContent {
          Text(text)
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(isLightColor(color) ? .black : .white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
      }
    } else {
      // Fallback to standard content types
      switch item.contentType {
      case .text, .rtf, .html:
        // Code/Rich Text Preview
        // If we have RTF or HTML, we assume it might be code with syntax highlighting
        if item.rtfData != nil || item.htmlContent != nil {
          RichTextPreview(
            rtfData: item.rtfData,
            htmlContent: item.htmlContent,
            textContent: item.textContent,
            isCode: isCodeSource
          )
          // Removed padding to fill the card
        } else if let text = item.textContent {
          // Plain text
          VStack(alignment: .leading) {
            Text(text)
              .font(.body)
              .foregroundStyle(.primary)
              .multilineTextAlignment(.leading)
              .lineLimit(8)
              .frame(maxWidth: .infinity, alignment: .topLeading)
            Spacer()
          }
          .padding(12)  // Added padding back for plain text
        }

      case .image:
        if let image = item.image {
          Image(nsImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: cardWidth, height: cardHeight - headerHeight)
            .clipped()
        }

      case .fileURL:
        if let fileURLs = item.fileURLs, !fileURLs.isEmpty, let first = fileURLs.first {
          let url = URL(fileURLWithPath: first)
          let fileIcon = NSWorkspace.shared.icon(forFile: first)

          VStack(spacing: 8) {
            Image(nsImage: fileIcon)
              .resizable()
              .aspectRatio(contentMode: .fit)
              .frame(width: 80, height: 80)

            VStack(spacing: 2) {
              Text(url.lastPathComponent)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.center)

              if let fileSize = getFileSize(for: first) {
                Text(fileSize)
                  .font(.system(size: 9))
                  .foregroundStyle(.secondary)
              }
            }
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .padding(12)  // Added padding back
        }

      case .url:
        // URL Preview with OpenGraph
        if let urlString = item.urlString, let url = URL(string: urlString) {
          LinkPreviewView(
            url: url,
            fallbackIcon: "safari.fill",
            translucentChrome: isTranslucent,
            onImageLoad: { urlHasPreviewImage = $0 }
          )
        } else {
          VStack(spacing: 6) {
            Image(systemName: "link")
              .font(.system(size: 32))
              .foregroundStyle(typeColor.opacity(0.8))
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .padding(12)  // Added padding back
        }

      case .color:
        // This case is effectively handled by detectedColor above, but kept for safety
        if let color = item.color {
          ZStack {
            Color(nsColor: color)
          }
        }

      default:
        VStack {
          Image(systemName: item.contentType.iconName)
            .font(.system(size: 32))
            .foregroundStyle(.secondary.opacity(0.5))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(12)  // Added padding back
      }
    }
  }

  // Helper to get file size
  private func getFileSize(for path: String) -> String? {
    guard let attributes = try? FileManager.default.attributesOfItem(atPath: path),
      let fileSize = attributes[.size] as? Int64
    else {
      return nil
    }
    return ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
  }

  // Helper to determine if a color is light or dark for contrast text
  private func isLightColor(_ color: NSColor) -> Bool {
    guard let rgb = color.usingColorSpace(.sRGB) else { return true }
    // Calculate luminance
    let luminance =
      0.299 * rgb.redComponent + 0.587 * rgb.greenComponent + 0.114 * rgb.blueComponent
    return luminance > 0.5
  }

  private var isCodeSource: Bool {
    guard let bundleID = item.sourceAppBundleID?.lowercased() else { return false }
    return bundleID.contains("jetbrains") || bundleID.contains("code") || bundleID.contains("xcode")
      || bundleID.contains("terminal") || bundleID.contains("iterm")
  }
}
