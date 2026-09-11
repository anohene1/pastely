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
        
        // Every pixel the icon actually draws, vibrant or not. Doubles as
        // the denominator for "does this icon have any colour in it?" and
        // as the sample set for the monochrome fallback.
        var opaqueCount = 0
        var vibrantCount = 0
        var opaqueTotal = (r: CGFloat(0), g: CGFloat(0), b: CGFloat(0))
        
        for y in 0..<methodHeight {
            for x in 0..<methodWidth {
                let index = (y * bytesPerRow) + (x * bytesPerPixel)
                
                let a = CGFloat(rawData[index + 3]) / 255.0
                
                // Skip transparent
                if a < 0.1 { continue }
                
                // The context is premultiplied, so an anti-aliased edge
                // pixel arrives already scaled down by its own alpha.
                // Undo that, or every icon reads darker and flatter than
                // it is — which matters most for the fallback below.
                let r = min(CGFloat(rawData[index]) / 255.0 / a, 1.0)
                let g = min(CGFloat(rawData[index + 1]) / 255.0 / a, 1.0)
                let b = min(CGFloat(rawData[index + 2]) / 255.0 / a, 1.0)
                
                opaqueCount += 1
                opaqueTotal.r += r
                opaqueTotal.g += g
                opaqueTotal.b += b
                
                // Convert to HSB
                let nsColor = NSColor(red: r, green: g, blue: b, alpha: 1.0)
                var hue: CGFloat = 0
                var sat: CGFloat = 0
                var bri: CGFloat = 0
                var alpha: CGFloat = 0
                nsColor.getHue(&hue, saturation: &sat, brightness: &bri, alpha: &alpha)
                
                // Filter out boring pixels
                // Saturation < 0.25 is basically gray/white
                // Brightness < 0.2 is black
                if sat > 0.25 && bri > 0.2 {
                    // Check for super bright white-ish colors that might slip through low saturation
                    if bri > 0.9 && sat < 0.3 { continue }
                    
                    // Determine bucket
                    // Hue is 0.0-1.0
                    let bucketIndex = Int(hue * CGFloat(hueBuckets.count))
                    let safeIndex = min(bucketIndex, hueBuckets.count - 1)
                    
                    vibrantCount += 1
                    hueBuckets[safeIndex] += 1
                    hueBucketColors[safeIndex].append((r, g, b))
                }
            }
        }
        
        guard opaqueCount > 0 else { return nil }
        
        // Find winning bucket
        var maxCount = 0
        var winningBucketIndex = -1
        
        for (index, count) in hueBuckets.enumerated() {
            if count > maxCount {
                maxCount = count
                winningBucketIndex = index
            }
        }
        
        // Only trust a hue if the icon is meaningfully coloured to begin
        // with. Measuring the icon's overall vibrancy rather than the
        // winning bucket's own share is what separates the two cases
        // cleanly: monochrome icons (Cursor, Terminal) come back at 0%,
        // while every coloured icon clears 24% — even ones like Figma's
        // that spread a handful of colours across separate buckets and so
        // have no single dominant bucket. The absolute floor then rules
        // out a couple of stray tinted pixels deciding the whole header.
        let minimumVibrantShare = CGFloat(0.10)
        let isSignificant =
            winningBucketIndex != -1
            && maxCount >= 20
            && CGFloat(vibrantCount) / CGFloat(opaqueCount) >= minimumVibrantShare
        
        // Average the colors in the winner
        if isSignificant {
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
        
        // Nothing vibrant enough to name: a monochrome icon like Cursor's
        // or Terminal's. Fall back to the icon's own average rather than
        // to the content-type palette, which is how a black-and-white app
        // used to end up wearing an amber header.
        return neutral(
            from: (
                r: opaqueTotal.r / CGFloat(opaqueCount),
                g: opaqueTotal.g / CGFloat(opaqueCount),
                b: opaqueTotal.b / CGFloat(opaqueCount)
            )
        )
    }
    
    /// Turns an icon's average into a header colour: keeps whatever faint
    /// tint it has, drops the rest of the saturation, and pins brightness
    /// into a band where the header's white label and translucent icon
    /// plate stay readable in both light and dark mode.
    private static func neutral(
        from average: (r: CGFloat, g: CGFloat, b: CGFloat)
    ) -> Color {
        let nsColor = NSColor(
            red: average.r,
            green: average.g,
            blue: average.b,
            alpha: 1.0
        )
        
        var hue: CGFloat = 0
        var sat: CGFloat = 0
        var bri: CGFloat = 0
        var alpha: CGFloat = 0
        nsColor.getHue(&hue, saturation: &sat, brightness: &bri, alpha: &alpha)
        
        return Color(
            hue: Double(hue),
            saturation: Double(min(sat, 0.12)),
            brightness: Double(min(max(bri, 0.28), 0.62))
        )
    }
}
