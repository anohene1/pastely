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
        
        // Resize to small grid for performance
        let methodWidth = 50
        let methodHeight = 50
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * methodWidth
        let bitsPerComponent = 8
        
        var rawData = [UInt8](repeating: 0, count: Int(methodWidth * methodHeight * bytesPerPixel))
        
        guard let context = CGContext(
            data: &rawData,
            width: methodWidth,
            height: methodHeight,
            bitsPerComponent: bitsPerComponent,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ) else { return nil }
        
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: methodWidth, height: methodHeight))
        
        // Buckets for hue (0-360 degrees, partitioned into sections)
        // We us 30 buckets, so each captures 12 degrees of hue
        var hueBuckets = [Int](repeating: 0, count: 30)
        var hueBucketColors = [[(r: CGFloat, g: CGFloat, b: CGFloat)]](repeating: [], count: 30)
        
        for y in 0..<methodHeight {
            for x in 0..<methodWidth {
                let index = (y * bytesPerRow) + (x * bytesPerPixel)
                
                // Parse RGB
                let r = CGFloat(rawData[index]) / 255.0
                let g = CGFloat(rawData[index + 1]) / 255.0
                let b = CGFloat(rawData[index + 2]) / 255.0
                let a = CGFloat(rawData[index + 3]) / 255.0
                
                // Skip transparent
                if a < 0.1 { continue }
                
                // Convert to HSB
                let nsColor = NSColor(red: r, green: g, blue: b, alpha: 1.0)
                var hue: CGFloat = 0
                var sat: CGFloat = 0
                var bri: CGFloat = 0
                var alpha: CGFloat = 0
                nsColor.getHue(&hue, saturation: &sat, brightness: &bri, alpha: &alpha)
                
                // Filter out boring pixels
                // Saturation < 0.2 is basically gray/white
                // Brightness < 0.15 is black
                if sat > 0.25 && bri > 0.2 {
                    // Check for super bright white-ish colors that might slip through low saturation
                    if bri > 0.9 && sat < 0.3 { continue }
                    
                    // Determine bucket
                    // Hue is 0.0-1.0
                    let bucketIndex = Int(hue * CGFloat(hueBuckets.count))
                    let safeIndex = min(bucketIndex, hueBuckets.count - 1)
                    
                    hueBuckets[safeIndex] += 1
                    hueBucketColors[safeIndex].append((r, g, b))
                }
            }
        }
        
        // Find winning bucket
        var maxCount = 0
        var winningBucketIndex = -1
        
        for (index, count) in hueBuckets.enumerated() {
            if count > maxCount {
                maxCount = count
                winningBucketIndex = index
            }
        }
        
        // Average the colors in the winner
        if winningBucketIndex != -1 {
            let colors = hueBucketColors[winningBucketIndex]
            var rTotal: CGFloat = 0
            var gTotal: CGFloat = 0
            var bTotal: CGFloat = 0
            
            for c in colors {
                rTotal += c.r
                gTotal += c.g
                bTotal += c.b
            }
            
            let count = CGFloat(colors.count)
            return Color(red: rTotal / count, green: gTotal / count, blue: bTotal / count)
        }
        
        // Fallback to simple average if no vibrant colors found
        // Use the original simple logic for fallback (re-scanning raw data is cheap enough or just simplified here)
        return nil
    }
}
