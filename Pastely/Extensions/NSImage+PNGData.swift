//
//  NSImage+PNGData.swift
//  Pastely
//

import AppKit

extension NSImage {
  func pngData() -> Data? {
    guard let tiffData = tiffRepresentation,
      let bitmapImage = NSBitmapImageRep(data: tiffData)
    else {
      return nil
    }

    return bitmapImage.representation(
      using: .png,
      properties: [:]
    )
  }
}
