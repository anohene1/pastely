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
                textView.textStorage?.setAttributedString(attributedString)
                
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
        
        if let htmlContent = htmlContent, let data = htmlContent.data(using: .utf8) {
            if let attributedString = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.html], documentAttributes: nil) {
                textView.textStorage?.setAttributedString(attributedString)
                
                // Check for background color in HTML attributed string
                var backgroundColor: NSColor? = nil
                if attributedString.length > 0 {
                     backgroundColor = attributedString.attribute(.backgroundColor, at: 0, effectiveRange: nil) as? NSColor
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
}
