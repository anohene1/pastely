//
//  RichTextPreview.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import SwiftUI
import AppKit

struct RichTextPreview: NSViewRepresentable {
    let rtfData: Data?
    let htmlContent: String?
    let textContent: String?
    let isCode: Bool
    
    init(rtfData: Data? = nil, htmlContent: String? = nil, textContent: String? = nil, isCode: Bool = false) {
        self.rtfData = rtfData
        self.htmlContent = htmlContent
        self.textContent = textContent
        self.isCode = isCode
    }
    
    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = false
        scrollView.hasHorizontalScroller = false
        
        let textView = NSTextView()
        textView.isEditable = false
        textView.isSelectable = false
        textView.drawsBackground = false
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainerInset = NSSize(width: 10, height: 10) // Added padding
        
        // Important for performance in lists
        textView.layoutManager?.allowsNonContiguousLayout = true
        
        // Ensure text view resizes with scroll view
        textView.autoresizingMask = [.width]
        
        scrollView.documentView = textView
        return scrollView
    }
    
    func updateNSView(_ nsView: NSScrollView, context: Context) {
        guard let textView = nsView.documentView as? NSTextView else { return }
        
        if let rtfData = rtfData {
            var docAttributes: NSDictionary? = nil
            if let attributedString = try? NSAttributedString(data: rtfData, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: &docAttributes) {
                let mutableAStr = NSMutableAttributedString(attributedString: attributedString)
                ensureAdaptiveColor(in: mutableAStr)
                textView.textStorage?.setAttributedString(mutableAStr)
                
                var backgroundColor: NSColor? = docAttributes?[NSAttributedString.DocumentAttributeKey.backgroundColor] as? NSColor
                
                // Fallback: Check first character for background color if document attribute is missing
                if backgroundColor == nil && attributedString.length > 0 {
                    backgroundColor = attributedString.attribute(.backgroundColor, at: 0, effectiveRange: nil) as? NSColor
                }
                
                if let bgColor = backgroundColor {
                    textView.backgroundColor = bgColor
                    textView.drawsBackground = true
                    
                    // Ensure the scroll view also has the background color to fill the area
                    nsView.backgroundColor = bgColor
                    nsView.drawsBackground = true
                } else {
                    textView.drawsBackground = false
                    nsView.drawsBackground = false
                }
                return
            }
        }
        
        if let htmlContent = htmlContent {
            let data: Data?
            
            // Check if it's already a full HTML document to avoid double wrapping
            if htmlContent.localizedCaseInsensitiveContains("<html") {
                data = htmlContent.data(using: .utf8)
            } else {
                // Simplified HTML wrapper - just enough structure
                let wrappedHTML = """
                <!DOCTYPE html>
                <html>
                <body style="margin: 0; padding: 0;">
                \(htmlContent)
                </body>
                </html>
                """
                data = wrappedHTML.data(using: .utf8)
            }
            
            if let data = data {
                if let attributedString = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.html], documentAttributes: nil) {
                    
                    let finalString: NSAttributedString
                    
                    if isCode {
                        // Extract font family from HTML to help fallback
                        let requestedFontFamily = extractFontFamily(from: htmlContent)
                        
                        // Post-process: Only replace Times New Roman/Courier (fallbacks)
                        let mutableString = NSMutableAttributedString(attributedString: attributedString)
                        let range = NSRange(location: 0, length: mutableString.length)
                        
                        mutableString.enumerateAttribute(.font, in: range, options: []) { value, range, stop in
                            guard let oldFont = value as? NSFont else { return }
                            
                            // Check if it's a fallback
                            let fontName = oldFont.fontName.lowercased()
                            let familyName = oldFont.familyName?.lowercased() ?? ""
                            
                            if fontName.contains("times") || familyName.contains("times") || fontName.contains("courier") || familyName.contains("courier") {
                                // Try to restore the requested font if possible
                                var newFont: NSFont?
                                
                                if let family = requestedFontFamily {
                                    // Use NSFontManager with explicit weight
                                    // Weight 5 = Book/Regular, Weight 6 = Medium
                                    var traitMask: NSFontTraitMask = []
                                    let oldTraits = oldFont.fontDescriptor.symbolicTraits
                                    
                                    if oldTraits.contains(.italic) {
                                        traitMask.insert(.italicFontMask)
                                    }
                                    if oldTraits.contains(.bold) {
                                        traitMask.insert(.boldFontMask)
                                    }
                                    
                                    // Weight 5 corresponds to "Book" in this font family
                                    newFont = NSFontManager.shared.font(
                                        withFamily: family,
                                        traits: traitMask,
                                        weight: 5,
                                        size: oldFont.pointSize
                                    )
                                }
                                
                                // If requested font failed or wasn't found, fallback to Menlo/System Mono
                                if newFont == nil {
                                    let traits = oldFont.fontDescriptor.symbolicTraits
                                    var newFontDescriptor = NSFontDescriptor(name: "Menlo-Regular", size: oldFont.pointSize)
                                    
                                    if traits.contains(.bold) {
                                        let newTraits = newFontDescriptor.symbolicTraits.union(.bold)
                                        newFontDescriptor = newFontDescriptor.withSymbolicTraits(newTraits)
                                    }
                                    if traits.contains(.italic) {
                                        let newTraits = newFontDescriptor.symbolicTraits.union(.italic)
                                        newFontDescriptor = newFontDescriptor.withSymbolicTraits(newTraits)
                                    }
                                    
                                    newFont = NSFont(descriptor: newFontDescriptor, size: oldFont.pointSize)
                                            ?? NSFont.monospacedSystemFont(ofSize: oldFont.pointSize, weight: traits.contains(.bold) ? .bold : .regular)
                                }
                                
                                if let finalFont = newFont {
                                    mutableString.addAttribute(.font, value: finalFont, range: range)
                                }
                            }
                        }
                        ensureAdaptiveColor(in: mutableString)
                        finalString = mutableString
                    } else {
                        let mutableString = NSMutableAttributedString(attributedString: attributedString)
                        ensureAdaptiveColor(in: mutableString)
                        finalString = mutableString
                    }
                    
                    textView.textStorage?.setAttributedString(finalString)
                    
                    // Check for background color in string
                    var backgroundColor: NSColor? = nil
                    if finalString.length > 0 {
                         backgroundColor = finalString.attribute(.backgroundColor, at: 0, effectiveRange: nil) as? NSColor
                    }
                    
                    if let bgColor = backgroundColor {
                        textView.backgroundColor = bgColor
                        textView.drawsBackground = true
                        nsView.backgroundColor = bgColor
                        nsView.drawsBackground = true
                    } else {
                        textView.drawsBackground = false
                        nsView.drawsBackground = false
                    }
                    return
                }
            }
        }
        
        if let text = textContent {
            let font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: NSColor.labelColor
            ]
            let attributedString = NSAttributedString(string: text, attributes: attributes)
            textView.textStorage?.setAttributedString(attributedString)
            textView.drawsBackground = false
            nsView.drawsBackground = false
        }
    }

    private func extractFontFamily(from html: String) -> String? {
        // Look for font-family:'Something' or font-family: Something
        let pattern = "font-family:\\s*['\"]?([^;,'\"]+)['\"]?"
        
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else {
            return nil
        }
        
        let range = NSRange(location: 0, length: html.utf16.count)
        if let match = regex.firstMatch(in: html, options: [], range: range) {
            if let fontRange = Range(match.range(at: 1), in: html) {
                return String(html[fontRange])
            }
        }
        
        return nil
    }
    
    /// Ensures text is readable in dark mode by converting black/dark text on transparent backgrounds to adaptive label color
    private func ensureAdaptiveColor(in attributedString: NSMutableAttributedString) {
        let range = NSRange(location: 0, length: attributedString.length)
        
        attributedString.enumerateAttributes(in: range, options: []) { attributes, range, stop in
            let backgroundColor = attributes[.backgroundColor] as? NSColor
            let foregroundColor = attributes[.foregroundColor] as? NSColor
            
            // Only modify if there is NO background color (transparent)
            if backgroundColor == nil {
                var shouldReplace = false
                
                if foregroundColor == nil {
                    // No color specified -> default is black, which works in light mode but fails in dark mode
                    // Change to labelColor to be adaptive
                    shouldReplace = true
                } else if let color = foregroundColor {
                    // Check if color is black or very dark
                    if let rgb = color.usingColorSpace(.sRGB) {
                        let brightness = (rgb.redComponent * 0.299) + (rgb.greenComponent * 0.587) + (rgb.blueComponent * 0.114)
                        if brightness < 0.1 { // Very dark
                            shouldReplace = true
                        }
                    } else if color.catalogNameComponent == "System" && color.colorNameComponent == "black" {
                        shouldReplace = true
                    }
                }
                
                if shouldReplace {
                    attributedString.addAttribute(.foregroundColor, value: NSColor.labelColor, range: range)
                }
            }
        }
    }
}
