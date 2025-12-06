//
//  ColorParser.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import AppKit

struct ColorParser {
    
    static func parse(text: String) -> NSColor? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if trimmed.hasPrefix("#") {
            return parseHex(trimmed)
        } else if trimmed.lowercased().hasPrefix("rgb") {
            return parseRGB(trimmed)
        } else if trimmed.count == 6 || trimmed.count == 3 {
             // Try parsing as hex even without #
             return parseHex("#" + trimmed)
        }
        
        return nil
    }
    
    private static func parseHex(_ hex: String) -> NSColor? {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")
        
        var rgb: UInt64 = 0
        
        guard Scanner(string: hexSanitized).scanHexInt64(&rgb) else { return nil }
        
        let length = hexSanitized.count
        
        let r, g, b, a: CGFloat
        
        if length == 6 {
            r = CGFloat((rgb & 0xFF0000) >> 16) / 255.0
            g = CGFloat((rgb & 0x00FF00) >> 8) / 255.0
            b = CGFloat(rgb & 0x0000FF) / 255.0
            a = 1.0
        } else if length == 8 {
            r = CGFloat((rgb & 0xFF000000) >> 24) / 255.0
            g = CGFloat((rgb & 0x00FF0000) >> 16) / 255.0
            b = CGFloat((rgb & 0x0000FF00) >> 8) / 255.0
            a = CGFloat(rgb & 0x000000FF) / 255.0
        } else if length == 3 {
            var rgb: UInt64 = 0
            Scanner(string: hexSanitized).scanHexInt64(&rgb)
            r = CGFloat((rgb & 0xF00) >> 8) / 15.0
            g = CGFloat((rgb & 0x0F0) >> 4) / 15.0
            b = CGFloat(rgb & 0x00F) / 15.0
            a = 1.0
        } else {
            return nil
        }
        
        return NSColor(red: r, green: g, blue: b, alpha: a)
    }
    
    private static func parseRGB(_ text: String) -> NSColor? {
        // Basic parsing for rgb(r, g, b)
        let pattern = #"rgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return nil }
        
        let nsString = text as NSString
        let results = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsString.length))
        
        if let match = results.first {
            let rString = nsString.substring(with: match.range(at: 1))
            let gString = nsString.substring(with: match.range(at: 2))
            let bString = nsString.substring(with: match.range(at: 3))
            
            if let r = Double(rString), let g = Double(gString), let b = Double(bString) {
                return NSColor(red: r/255.0, green: g/255.0, blue: b/255.0, alpha: 1.0)
            }
        }
        
        return nil
    }
}
