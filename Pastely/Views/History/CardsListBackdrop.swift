//
//  CardsListBackdrop.swift
//  Pastely
//

import AppKit
import SwiftUI

/// A tint-free backdrop blur behind the complete cards list.
struct CardsListBackdrop: NSViewRepresentable {
  let position: HistoryWindowPosition

  func makeNSView(context: Context) -> TintFreeBackdropView {
    TintFreeBackdropView(
      blurRadius: 2,
      position: position
    )
  }

  func updateNSView(_ nsView: TintFreeBackdropView, context: Context) {
    nsView.blurRadius = 2
    nsView.position = position
  }
}

struct EdgeBlurTint: View {
  let position: HistoryWindowPosition

  private var gradientStops: [Gradient.Stop] {
    [
      .init(color: .clear, location: 0),
      .init(
        color: .black.opacity(0.07),
        location: position.isVertical ? 0.3 : 0.42
      ),
      .init(color: .black.opacity(0.07), location: 1),
    ]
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
      return [
        .init(color: .clear, location: 0),
        .init(color: .white, location: 0.035),
        .init(color: .white, location: 0.76),
        .init(color: .clear, location: 0.89),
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

    guard let backdropLayer else { return }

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

    layer?.addSublayer(backdropLayer)
  }

  required init?(coder: NSCoder) {
    nil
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

    func smoothstep(_ value: CGFloat) -> CGFloat {
      let t = min(1, max(0, value))
      return t * t * (3 - (2 * t))
    }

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
          fadeLength = w * 0.3
        case .right:
          distanceFromFreeEdge = px
          fadeLength = w * 0.3
        case .top:
          distanceFromFreeEdge = py
          fadeLength = h * 0.42
        case .bottom:
          distanceFromFreeEdge = h - py
          fadeLength = h * 0.42
        }
        let directionalStrength = smoothstep(
          distanceFromFreeEdge / fadeLength
        )

        let horizontalEdge = min(
          smoothstep(px / edgeFeather),
          smoothstep((w - px) / edgeFeather)
        )
        let verticalEdge: CGFloat
        switch position {
        case .top:
          verticalEdge = min(
            smoothstep(py / edgeFeather),
            smoothstep((h - 40 - py) / edgeFeather)
          )
        case .bottom:
          verticalEdge = min(
            smoothstep((py - 40) / edgeFeather),
            smoothstep((h - py) / edgeFeather)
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
