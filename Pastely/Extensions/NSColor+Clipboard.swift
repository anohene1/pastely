//
//  NSColor+Clipboard.swift
//  Pastely
//

import AppKit

extension NSColor {
  convenience init?(from pasteboard: NSPasteboard) {
    guard let colorData = pasteboard.data(forType: .color),
      let color = try? NSKeyedUnarchiver.unarchivedObject(
        ofClass: NSColor.self,
        from: colorData
      )
    else {
      return nil
    }

    self.init(
      calibratedRed: color.redComponent,
      green: color.greenComponent,
      blue: color.blueComponent,
      alpha: color.alphaComponent
    )
  }

  var hexString: String {
    guard let rgbColor = usingColorSpace(.deviceRGB) else {
      return "#000000"
    }

    let red = Int(round(rgbColor.redComponent * 255))
    let green = Int(round(rgbColor.greenComponent * 255))
    let blue = Int(round(rgbColor.blueComponent * 255))
    return String(format: "#%02X%02X%02X", red, green, blue)
  }
}
