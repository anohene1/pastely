//
//  ClipboardContentType.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import Foundation

enum ClipboardContentType: String, Codable {
    case text
    case rtf
    case html
    case image
    case fileURL
    case url
    case color
    case pdf
    case multiple // Multiple types available
    case unknown

    var displayName: String {
        switch self {
        case .text:
            return "Text"
        case .rtf:
            return "Text"
        case .html:
            return "Text"
        case .image:
            return "Image"
        case .fileURL:
            return "File"
        case .url:
            return "Link"
        case .color:
            return "Color"
        case .pdf:
            return "PDF"
        case .multiple:
            return "Multiple"
        case .unknown:
            return "Unknown"
        }
    }

    var iconName: String {
        switch self {
        case .text:
            return "doc.text"
        case .rtf:
            return "doc.richtext"
        case .html:
            return "chevron.left.forwardslash.chevron.right"
        case .image:
            return "photo"
        case .fileURL:
            return "doc"
        case .url:
            return "link"
        case .color:
            return "paintpalette"
        case .pdf:
            return "doc.text.image"
        case .multiple:
            return "square.stack.3d.up"
        case .unknown:
            return "questionmark.circle"
        }
    }
}
