// Renders the Pastely disk image background at 1x and 2x.
//   swift MakeBackground.swift <output-dir>
//
// The canvas is 640×400pt: the same size the installer window is set to,
// so the artwork lines up with the icon positions Finder is given.

import AppKit
import Foundation

let CANVAS = CGSize(width: 640, height: 400)

// Sampled straight out of the app icon: its backdrop runs cyan #9EEFED
// to blue #68B9F0, and the clipboard on top is coral #FF988E.
//
// The backdrop here is a heavily lightened version of that sky. Using
// the icon's own blue at full strength would camouflage the icon
// against it, so the saturated pair is spent on the accent instead.
func rgb(_ r: Int, _ g: Int, _ b: Int, _ a: CGFloat = 1) -> CGColor {
  CGColor(
    red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255,
    alpha: a)
}

let SKY_TOP = rgb(0xF4, 0xFC, 0xFD)
let SKY_BOTTOM = rgb(0xDD, 0xEF, 0xFC)
let CYAN = (r: 0x9E, g: 0xEF, b: 0xED)
let CORAL = (r: 0xFF, g: 0x98, b: 0x8E)
let INK = rgb(0x1B, 0x3B, 0x4B)
let INK_DIM = rgb(0x53, 0x77, 0x8A)
let INK_FAINT = rgb(0x7E, 0x9B, 0xAB)

// Where the two icons sit. Kept here because the artwork — the arrow,
// the plate under each icon — has to agree with the positions the
// AppleScript hands Finder. ICON_CENTER_Y must match build-dmg.sh.
let ICON_SIZE: CGFloat = 128
let ICON_CENTER_Y: CGFloat = 214
let APP_CENTER = CGPoint(x: 170, y: ICON_CENTER_Y)
let DEST_CENTER = CGPoint(x: 470, y: ICON_CENTER_Y)

// Finder centres the 128pt icon on the position it's given and draws the
// label underneath. Measured off a mounted volume: the label's descender
// lands ~83pt below the icon centre — so a plate centred on the icon
// leaves the name hanging out of the bottom.
let LABEL_BOTTOM_OFFSET: CGFloat = 83
let PLATE_PAD: CGFloat = 20
let PLATE_TOP = ICON_CENTER_Y - ICON_SIZE / 2 - PLATE_PAD
let PLATE_BOTTOM = ICON_CENTER_Y + LABEL_BOTTOM_OFFSET + PLATE_PAD
let PLATE_SIDE = PLATE_BOTTOM - PLATE_TOP
/// The plate's own centre — lower than the icon's, because of the label.
/// Anything meant to read as centred between the plates keys off this.
let PLATE_CENTER_Y = (PLATE_TOP + PLATE_BOTTOM) / 2

func render(scale: CGFloat) -> Data {
  let pixels = CGSize(width: CANVAS.width * scale, height: CANVAS.height * scale)
  let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(pixels.width),
    pixelsHigh: Int(pixels.height),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
  )!
  // Deliberately NOT overriding rep.size: leaving each rep at its pixel
  // dimensions is what lets `tiffutil -cathidpicheck` pair them as 1x/2x.
  // Tagging the 2x as 144dpi here makes Finder draw it at pixel size.

  NSGraphicsContext.saveGraphicsState()
  let gc = NSGraphicsContext(bitmapImageRep: rep)!
  let ctx = gc.cgContext
  ctx.scaleBy(x: scale, y: scale)

  // AppKit's origin is bottom-left; everything below is authored in
  // top-left coordinates, so flip the CTM once. Text is then drawn
  // through a graphics context marked flipped, so AppKit agrees with
  // the CTM instead of undoing it.
  ctx.translateBy(x: 0, y: CANVAS.height)
  ctx.scaleBy(x: 1, y: -1)
  NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)

  drawBackdrop(ctx)
  drawGlow(ctx)
  drawIconPlates(ctx)
  drawArrow(ctx)
  drawType(ctx)

  NSGraphicsContext.restoreGraphicsState()
  return rep.representation(using: .png, properties: [:])!
}

func drawBackdrop(_ ctx: CGContext) {
  let gradient = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: [SKY_TOP, SKY_BOTTOM] as CFArray,
    locations: [0, 1]
  )!
  ctx.drawLinearGradient(
    gradient,
    start: CGPoint(x: 0, y: 0),
    end: CGPoint(x: 0, y: CANVAS.height),
    options: []
  )
}

/// A cyan bloom behind the title — the top of the icon's own gradient,
/// kept faint so it tints the sky rather than colouring it.
func drawGlow(_ ctx: CGContext) {
  let glow = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: [
      rgb(CYAN.r, CYAN.g, CYAN.b, 0.55),
      rgb(CYAN.r, CYAN.g, CYAN.b, 0),
    ] as CFArray,
    locations: [0, 1]
  )!
  ctx.drawRadialGradient(
    glow,
    startCenter: CGPoint(x: CANVAS.width / 2, y: 30),
    startRadius: 0,
    endCenter: CGPoint(x: CANVAS.width / 2, y: 30),
    endRadius: 340,
    options: []
  )
}

/// A recessed plate under each icon so the drop target reads as a slot
/// to put something into, rather than decoration.
func drawIconPlates(_ ctx: CGContext) {
  for center in [APP_CENTER, DEST_CENTER] {
    let rect = CGRect(
      x: center.x - PLATE_SIDE / 2,
      y: PLATE_TOP,
      width: PLATE_SIDE,
      height: PLATE_SIDE
    )
    let path = CGPath(
      roundedRect: rect, cornerWidth: 28, cornerHeight: 28, transform: nil)

    // White plate lifted off the sky, so the drop target reads as a slot
    // to put something into.
    ctx.saveGState()
    ctx.setShadow(
      offset: CGSize(width: 0, height: 3),
      blur: 14,
      color: rgb(0x2B, 0x5F, 0x86, 0.14)
    )
    ctx.addPath(path)
    ctx.setFillColor(CGColor(gray: 1, alpha: 0.62))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.addPath(path)
    ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.85))
    ctx.setLineWidth(1)
    ctx.strokePath()
  }
}

/// Three chevrons pointing at the destination — motion implied without
/// animation, and it tells you which way to drag.
func drawArrow(_ ctx: CGContext) {
  let midY = PLATE_CENTER_Y
  let alphas: [CGFloat] = [0.22, 0.42, 0.75]

  // Centred in the gap between the plates, which — since both plates are
  // the same width — is simply the midpoint of the two icon columns.
  let spacing: CGFloat = 22
  let chevron: CGFloat = 11
  let groupWidth = CGFloat(alphas.count - 1) * spacing + chevron
  let startX = (APP_CENTER.x + DEST_CENTER.x) / 2 - groupWidth / 2

  for (i, alpha) in alphas.enumerated() {
    let x = startX + CGFloat(i) * spacing
    let path = CGMutablePath()
    path.move(to: CGPoint(x: x, y: midY - 11))
    path.addLine(to: CGPoint(x: x + 11, y: midY))
    path.addLine(to: CGPoint(x: x, y: midY + 11))
    ctx.addPath(path)
    ctx.setStrokeColor(rgb(CORAL.r, CORAL.g, CORAL.b, alpha))
    ctx.setLineWidth(3.5)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()
  }
}

func draw(
  _ text: String,
  _ font: NSFont,
  _ color: NSColor,
  centeredAt y: CGFloat,
  tracking: CGFloat = 0
) {
  let style = NSMutableParagraphStyle()
  style.alignment = .center
  let attrs: [NSAttributedString.Key: Any] = [
    .font: font,
    .foregroundColor: color,
    .paragraphStyle: style,
    .kern: tracking,
  ]
  let attributed = NSAttributedString(string: text, attributes: attrs)
  let height = attributed.size().height
  attributed.draw(
    with: CGRect(x: 0, y: y, width: CANVAS.width, height: height + 4),
    options: [.usesLineFragmentOrigin]
  )
}

func drawType(_ ctx: CGContext) {
  // Tracking tightens as type grows, opens up as it shrinks.
  draw(
    "Pastely",
    .systemFont(ofSize: 34, weight: .bold),
    NSColor(cgColor: INK)!,
    centeredAt: 52,
    tracking: -0.9
  )
  draw(
    "Clipboard history for the Mac",
    .systemFont(ofSize: 13, weight: .regular),
    NSColor(cgColor: INK_DIM)!,
    centeredAt: 95
  )
  draw(
    "Drag Pastely into your Applications folder",
    .systemFont(ofSize: 12, weight: .medium),
    NSColor(cgColor: INK_FAINT)!,
    centeredAt: 342,
    tracking: 0.2
  )
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
for (scale, name) in [(CGFloat(1), "background.png"), (CGFloat(2), "background@2x.png")] {
  let url = URL(fileURLWithPath: outDir).appendingPathComponent(name)
  try! render(scale: scale).write(to: url)
  print("wrote \(url.path)")
}
