//
//  CardsListBackdrop.swift
//  Pastely
//

import AppKit
import SwiftUI

/// Shared shaping for how the backdrop dissolves towards the desktop.
enum BackdropFalloff {
  /// How far the blur ramps up from the desktop-facing edge, as a
  /// fraction of the field, for the top and bottom positions.
  static let horizontalFadeFraction: CGFloat = 0.5

  /// Points of exact zero before the desktop-facing edge for the top
  /// and bottom positions. The fade completing strictly inside the
  /// field keeps the backdrop layer's own boundary — which sits right
  /// where the frame ends — out of the visible part of the ramp.
  static let freeEdgeMargin: CGFloat = 16

  /// How far the field hangs past the window on the screen-edge side
  /// for top and bottom. Measured on screen rather than derived from
  /// ClipboardHistoryView's offset and padding — the layout numbers
  /// suggest 38, but the rendered clip line sits ~14pt past the field's
  /// edge. The mask must reach zero by that line or the cut shows.
  static let screenEdgeOverhang: CGFloat = 12

  /// The ramp down to that zero, tucked between the bottom of the
  /// cards and the window edge. Runs on the same quintic curve as the
  /// desktop-facing fade so both ends of the field dissolve alike —
  /// just compressed, since there are only ~24 points to do it in.
  static let screenEdgeFeather: CGFloat = 24

  /// How far the blur ramps up for the left and right positions.
  static let verticalFadeFraction: CGFloat = 0.3

  /// Quintic smoothstep. Its first *and* second derivatives vanish at
  /// both ends, so the fade leaves the desktop-facing edge and settles
  /// into full strength without the visible seam a cubic curve leaves.
  static func ease(_ value: CGFloat) -> CGFloat {
    let t = min(1, max(0, value))
    return t * t * t * ((t * ((t * 6) - 15)) + 10)
  }

  /// Cubic smoothstep, used for the short feathering along the edges
  /// that run parallel to the screen edge.
  static func softEdge(_ value: CGFloat) -> CGFloat {
    let t = min(1, max(0, value))
    return t * t * (3 - (2 * t))
  }
}

/// A tint-free backdrop blur behind the complete cards list.
struct CardsListBackdrop: NSViewRepresentable {
  let position: HistoryWindowPosition

  /// Kept gentle: the field reads as atmosphere on the desktop, not
  /// frosted glass.
  private static let blurRadius: CGFloat = 1.5

  func makeNSView(context: Context) -> TintFreeBackdropView {
    TintFreeBackdropView(
      blurRadius: Self.blurRadius,
      position: position
    )
  }

  func updateNSView(_ nsView: TintFreeBackdropView, context: Context) {
    nsView.blurRadius = Self.blurRadius
    nsView.position = position
  }
}

struct EdgeBlurTint: View {
  let position: HistoryWindowPosition

  private var gradientStops: [Gradient.Stop] {
    if position.isVertical {
      return [
        .init(color: .clear, location: 0),
        .init(color: .black.opacity(0.07), location: 0.3),
        .init(color: .black.opacity(0.07), location: 1),
      ]
    }

    // Sample the same eased curve the blur mask uses so the tint and
    // the blur fade towards the desktop together, without the kinks a
    // straight two-stop ramp leaves at either end.
    let rampEnd = BackdropFalloff.horizontalFadeFraction
    var stops = stride(from: 0, through: 1, by: 0.125).map { step in
      Gradient.Stop(
        color: .black.opacity(
          0.07 * Double(BackdropFalloff.ease(CGFloat(step)))
        ),
        location: CGFloat(step) * rampEnd
      )
    }
    stops.append(.init(color: .black.opacity(0.07), location: 1))
    return stops
  }

  private var canonicalGradient: LinearGradient {
    LinearGradient(
      stops: gradientStops,
      startPoint: position.isVertical ? .leading : .top,
      endPoint: position.isVertical ? .trailing : .bottom
    )
  }

  private var horizontalScale: CGFloat {
    position == .left ? -1 : 1
  }

  private var verticalScale: CGFloat {
    position == .top ? -1 : 1
  }

  private var verticalMaskStops: [Gradient.Stop] {
    if !position.isVertical {
      // Location 0 is the desktop-facing edge in canonical orientation.
      // Held at clear until past the blur mask's free-edge margin so
      // the tint never outlives the blur; solid behind the cards; then
      // out by 0.89 — the window's clip line, mirroring the blur's
      // screen-edge feather — so no tint survives to the cut edge.
      return [
        .init(color: .clear, location: 0),
        .init(color: .clear, location: 0.05),
        .init(color: .white, location: 0.12),
        .init(color: .white, location: 0.90),
        .init(color: .clear, location: 0.965),
        .init(color: .clear, location: 1),
      ]
    }

    return [
      .init(color: .clear, location: 0),
      .init(color: .white, location: 0.025),
      .init(color: .white, location: 0.975),
      .init(color: .clear, location: 1),
    ]
  }

  var body: some View {
    Rectangle()
      .fill(canonicalGradient)
      .mask(
        Rectangle()
          .fill(
            LinearGradient(
              stops: verticalMaskStops,
              startPoint: .top,
              endPoint: .bottom
            )
          )
          .mask(
            LinearGradient(
              stops: [
                .init(color: .clear, location: 0),
                .init(color: .white, location: 0.05),
                .init(color: .white, location: 0.95),
                .init(color: .clear, location: 1),
              ],
              startPoint: .leading,
              endPoint: .trailing
            )
          )
      )
      .scaleEffect(x: horizontalScale, y: verticalScale)
      .allowsHitTesting(false)
  }
}

final class TintFreeBackdropView: NSView {
  private let backdropLayer: CALayer?
  private var blurFilter: AnyObject?
  private var blurMaskSize = CGSize.zero
  private var fallbackView: NSVisualEffectView?

  var blurRadius: CGFloat {
    didSet {
      blurFilter?.setValue(blurRadius, forKey: "inputRadius")
      backdropLayer?.setNeedsDisplay()
    }
  }

  var position: HistoryWindowPosition {
    didSet {
      guard position != oldValue else { return }
      blurMaskSize = .zero
      updateBlurMaskIfNeeded()
    }
  }

  init(
    blurRadius: CGFloat,
    position: HistoryWindowPosition
  ) {
    self.blurRadius = blurRadius
    self.position = position

    if let backdropType = NSClassFromString(
      "CABackdropLayer"
    ) as? CALayer.Type {
      backdropLayer = backdropType.init()
    } else {
      backdropLayer = nil
    }

    super.init(frame: .zero)

    wantsLayer = true
    layer?.backgroundColor = NSColor.clear.cgColor
    layer?.isOpaque = false
    layer?.masksToBounds = true

    guard let backdropLayer else {
      installFallbackBlur()
      return
    }

    backdropLayer.backgroundColor = NSColor.clear.cgColor
    backdropLayer.isOpaque = false
    backdropLayer.masksToBounds = true
    backdropLayer.setValue(1, forKey: "scale")
    backdropLayer.setValue(true, forKey: "allowsGroupOpacity")
    backdropLayer.setValue(true, forKey: "enabled")
    backdropLayer.setValue(true, forKey: "windowServerAware")
    backdropLayer.setValue(
      false,
      forKey: "disablesOccludedBackdropBlurs"
    )

    let filterClass: AnyObject? = NSClassFromString("CAFilter")
    let selector = NSSelectorFromString("filterWithType:")

    if let filterClass,
      filterClass.responds(to: selector),
      let filter = filterClass.perform(
        selector,
        with: "variableBlur"
      )?.takeUnretainedValue() as AnyObject?
    {
      filter.setValue(blurRadius, forKey: "inputRadius")
      filter.setValue(true, forKey: "inputNormalizeEdges")
      blurFilter = filter
      backdropLayer.filters = [filter]
    }

    guard blurFilter != nil else {
      // A backdrop layer with no variable blur samples what is behind
      // it and draws it straight back — no blur, just cost.
      installFallbackBlur()
      return
    }

    layer?.addSublayer(backdropLayer)
  }

  required init?(coder: NSCoder) {
    nil
  }

  /// Stand-in for when the private CoreAnimation backdrop is missing —
  /// a future macOS may rename or withdraw either piece. It carries the
  /// material's own tint, which is exactly what the private path exists
  /// to avoid, but the panel still reads as a blur rather than
  /// disappearing. Masked below with the same directional falloff.
  private func installFallbackBlur() {
    let effect = NSVisualEffectView(frame: bounds)
    effect.material = .hudWindow
    effect.blendingMode = .behindWindow
    effect.state = .active
    effect.autoresizingMask = [.width, .height]
    addSubview(effect)
    fallbackView = effect
  }

  override func layout() {
    super.layout()
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    backdropLayer?.frame = bounds
    CATransaction.commit()

    updateBlurMaskIfNeeded()
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    backdropLayer?.setValue(window != nil, forKey: "enabled")
    backdropLayer?.setValue(true, forKey: "windowServerAware")
    backdropLayer?.setValue(
      false,
      forKey: "disablesOccludedBackdropBlurs"
    )
  }

  private func updateBlurMaskIfNeeded() {
    let size = bounds.size
    guard size.width > 0,
      size.height > 0,
      size != blurMaskSize
    else {
      return
    }

    blurMaskSize = size

    guard
      let mask = Self.directionalBlurMask(
        for: size,
        position: position
      )
    else {
      return
    }

    if let fallbackView {
      fallbackView.frame = bounds
      fallbackView.maskImage = NSImage(cgImage: mask, size: size)
      return
    }

    blurFilter?.setValue(mask, forKey: "inputMaskImage")
    backdropLayer?.filters = blurFilter.map { [$0] }
    backdropLayer?.setNeedsDisplay()
  }

  private static func directionalBlurMask(
    for size: CGSize,
    position: HistoryWindowPosition
  ) -> CGImage? {
    let width = max(1, Int(ceil(size.width)))
    let height = max(1, Int(ceil(size.height)))
    let edgeFeather: CGFloat = 24
    var pixels = [UInt8](
      repeating: 0,
      count: width * height * 4
    )

    let smoothstep = BackdropFalloff.softEdge

    for y in 0..<height {
      for x in 0..<width {
        let px = CGFloat(x) + 0.5
        let py = CGFloat(y) + 0.5
        let w = CGFloat(width)
        let h = CGFloat(height)

        let distanceFromFreeEdge: CGFloat
        let fadeLength: CGFloat
        switch position {
        case .left:
          distanceFromFreeEdge = w - px
          fadeLength = w * BackdropFalloff.verticalFadeFraction
        case .right:
          distanceFromFreeEdge = px
          fadeLength = w * BackdropFalloff.verticalFadeFraction
        // Row 0 of the mask buffer is the TOP of the layer on screen.
        // For a bottom panel the desktop-facing (free) edge is the top
        // of the field; for a top panel it is the bottom.
        case .top:
          distanceFromFreeEdge = h - py - BackdropFalloff.freeEdgeMargin
          fadeLength = h * BackdropFalloff.horizontalFadeFraction
        case .bottom:
          distanceFromFreeEdge = py - BackdropFalloff.freeEdgeMargin
          fadeLength = h * BackdropFalloff.horizontalFadeFraction
        }
        let progress = distanceFromFreeEdge / fadeLength
        let directionalStrength =
          position.isVertical
          ? smoothstep(progress)
          : BackdropFalloff.ease(progress)

        let horizontalEdge = min(
          smoothstep(px / edgeFeather),
          smoothstep((w - px) / edgeFeather)
        )
        // The desktop-facing end is handled by the directional fade and
        // its margin. The screen-edge end feathers to zero exactly at
        // the window's clip line, so the blur covers the strip behind
        // the cards but the cut edge never shows.
        let verticalEdge: CGFloat
        switch position {
        case .top:
          verticalEdge = BackdropFalloff.ease(
            (py - BackdropFalloff.screenEdgeOverhang)
              / BackdropFalloff.screenEdgeFeather
          )
        case .bottom:
          verticalEdge = BackdropFalloff.ease(
            (h - BackdropFalloff.screenEdgeOverhang - py)
              / BackdropFalloff.screenEdgeFeather
          )
        case .left, .right:
          verticalEdge = min(
            smoothstep(py / edgeFeather),
            smoothstep((h - py) / edgeFeather)
          )
        }
        let strength =
          directionalStrength
          * horizontalEdge
          * verticalEdge
        let alpha = UInt8(
          min(
            255,
            max(0, Int((strength * 255).rounded()))
          )
        )
        let offset = ((y * width) + x) * 4

        pixels[offset] = alpha
        pixels[offset + 1] = alpha
        pixels[offset + 2] = alpha
        pixels[offset + 3] = alpha
      }
    }

    guard
      let provider = CGDataProvider(
        data: Data(pixels) as CFData
      )
    else {
      return nil
    }

    return CGImage(
      width: width,
      height: height,
      bitsPerComponent: 8,
      bitsPerPixel: 32,
      bytesPerRow: width * 4,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGBitmapInfo(
        rawValue: CGImageAlphaInfo.premultipliedLast.rawValue
      ),
      provider: provider,
      decode: nil,
      shouldInterpolate: true,
      intent: .defaultIntent
    )
  }
}
