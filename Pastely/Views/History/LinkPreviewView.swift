//
//  LinkPreviewView.swift
//  Pastely
//

import AppKit
import LinkPresentation
import SwiftUI

struct LinkPreviewView: View {
  let url: URL
  let fallbackIcon: String

  /// When true and no artwork has arrived, the description strip goes
  /// clear so the card's translucent base shows through.
  var translucentChrome: Bool = false

  /// Reports whether OpenGraph artwork loaded, so the owning card can
  /// switch itself opaque under a real image.
  var onImageLoad: ((Bool) -> Void)? = nil

  /// The owning card is hovered or keyboard selected, which is what lets
  /// a long URL scroll itself into view.
  var isActive: Bool = false

  @AppStorage(AppPreferenceKey.showFullLinkURL)
  private var showFullLinkURL = false

  @State private var image: NSImage?
  @State private var title: String?
  @State private var isLoading = true

  var body: some View {
    GeometryReader { geometry in
      VStack(spacing: 0) {
        previewImage(in: geometry.size)
        previewDescription
      }
    }
    .task {
      await loadMetadata()
    }
  }

  @ViewBuilder
  private func previewImage(in size: CGSize) -> some View {
    ZStack {
      if let image {
        Image(nsImage: image)
          .resizable()
          .aspectRatio(contentMode: .fill)
          .frame(
            width: size.width,
            height: size.height * 0.7
          )
          .clipped()
      } else {
        LinearGradient(
          colors: [
            .blue.opacity(0.1),
            .purple.opacity(0.1),
          ],
          startPoint: .topLeading,
          endPoint: .bottomTrailing
        )

        VStack {
          Image(systemName: fallbackIcon)
            .font(.system(size: 30))
            .foregroundStyle(.blue.opacity(0.5))

          if !isLoading {
            Text("No Preview")
              .font(.system(size: 10))
              .foregroundStyle(.secondary)
              .padding(.top, 4)
          }
        }
      }
    }
    .frame(height: size.height * 0.7)
  }

  private var previewDescription: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title ?? fallbackTitle)
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(.primary)
        .lineLimit(2)
        .multilineTextAlignment(.leading)

      MarqueeText(
        text: locationText,
        font: .system(size: 10),
        isActive: isActive
      )
      .foregroundStyle(.secondary)
    }
    .padding(10)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      translucentChrome && image == nil
        ? Color.clear
        : Color(nsColor: .controlBackgroundColor)
    )
  }

  /// The line under the title: the host alone by default, or the whole
  /// URL when the user has asked to see the path.
  private var locationText: String {
    guard showFullLinkURL else {
      return url.host ?? url.absoluteString
    }
    return url.absoluteString
  }

  private var fallbackTitle: String {
    isLoading ? "Loading…" : url.host ?? "Link"
  }

  private func loadMetadata() async {
    defer { isLoading = false }

    guard
      let metadata = await LinkPreviewService.shared.fetchMetadata(
        for: url
      )
    else {
      withAnimation {
        title = url.host ?? "Link"
      }
      return
    }

    withAnimation {
      title = metadata.title
    }

    guard let imageProvider = metadata.imageProvider else { return }

    do {
      let value = try await imageProvider.loadItem(
        forTypeIdentifier: "public.image",
        options: nil
      )
      guard let loadedImage = image(from: value) else { return }

      withAnimation {
        image = loadedImage
      }
      onImageLoad?(true)
    } catch {
      return
    }
  }

  private func image(from value: NSSecureCoding) -> NSImage? {
    if let image = value as? NSImage {
      return image
    }
    if let data = value as? Data {
      return NSImage(data: data)
    }
    if let url = value as? URL {
      return NSImage(contentsOf: url)
    }
    return nil
  }
}
