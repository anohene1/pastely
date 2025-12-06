//
//  ImageColorExtractor.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import AppKit
import SwiftUI

struct ImageColorExtractor {
    
    /// Extracts the dominant color from an NSImage.
    /// Returns nil if extraction fails.
    static func dominantColor(from image: NSImage) -> Color? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        
        let width = 40
        let height = 40
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * width
        let bitsPerComponent = 8
        
        var rawData = [UInt8](repeating: 0, count: Int(width * height * bytesPerPixel))
        
        guard let context = CGContext(
            data: &rawData,
            width: width,
            height: height,
            bitsPerComponent: bitsPerComponent,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ) else { return nil }
        
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        
        var rTotal: CGFloat = 0
        var gTotal: CGFloat = 0
        var bTotal: CGFloat = 0
        var count: CGFloat = 0
        
        for y in 0..<height {
            for x in 0..<width {
                let index = (y * bytesPerRow) + (x * bytesPerPixel)
                let alpha = CGFloat(rawData[index + 3]) / 255.0
                
                // Ignore transparent pixels and very dark/white pixels to find the "brand" color
                if alpha > 0.1 {
                    let r = CGFloat(rawData[index]) / 255.0
                    let g = CGFloat(rawData[index + 1]) / 255.0
                    let b = CGFloat(rawData[index + 2]) / 255.0
                    
                    // Simple saturation check to prefer colorful pixels
                    let maxC = max(r, max(g, b))
                    let minC = min(r, min(g, b))
                    let saturation = (maxC - minC) / maxC
                    
                    if saturation > 0.1 {
                        rTotal += r
                        gTotal += g
                        bTotal += b
                        count += 1
                    }
                }
            }
        }
        
        if count > 0 {
            return Color(red: rTotal / count, green: gTotal / count, blue: bTotal / count)
        }
        
        // Fallback: just average everything if no saturated pixels found
        return nil
    }
}
