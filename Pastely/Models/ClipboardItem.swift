//
//  ClipboardItem.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import Foundation
import SwiftData
import AppKit

@Model
final class ClipboardItem {
    var id: UUID
    var timestamp: Date
    var contentType: ClipboardContentType
    var changeCount: Int

    // Content storage
    var textContent: String?
    var rtfData: Data?
    var htmlContent: String?
    var imageData: Data?
    var fileURLs: [String]?
    var urlString: String?
    var colorData: Data? // Archived NSColor
    var pdfData: Data?

    // Metadata
    var sourceApplication: String
    var sourceAppBundleID: String?

    // Computed properties
    var hasMultipleTypes: Bool {
        var typeCount = 0
        if textContent != nil { typeCount += 1 }
        if imageData != nil { typeCount += 1 }
        if fileURLs != nil { typeCount += 1 }
        if urlString != nil { typeCount += 1 }
        return typeCount > 1
    }

    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        contentType: ClipboardContentType,
        changeCount: Int,
        textContent: String? = nil,
        rtfData: Data? = nil,
        htmlContent: String? = nil,
        imageData: Data? = nil,
        fileURLs: [String]? = nil,
        urlString: String? = nil,
        colorData: Data? = nil,
        pdfData: Data? = nil,
        sourceApplication: String,
        sourceAppBundleID: String? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.contentType = contentType
        self.changeCount = changeCount
        self.textContent = textContent
        self.rtfData = rtfData
        self.htmlContent = htmlContent
        self.imageData = imageData
        self.fileURLs = fileURLs
        self.urlString = urlString
        self.colorData = colorData
        self.pdfData = pdfData
        self.sourceApplication = sourceApplication
        self.sourceAppBundleID = sourceAppBundleID
    }

    // Helper to get NSImage from stored data
    var image: NSImage? {
        guard let imageData = imageData else { return nil }
        return NSImage(data: imageData)
    }

    // Helper to get NSColor from stored data
    var color: NSColor? {
        guard let colorData = colorData else { return nil }
        return try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: colorData)
    }

    // Helper to get file URLs
    var fileURLObjects: [URL] {
        guard let fileURLs = fileURLs else { return [] }
        return fileURLs.compactMap { URL(fileURLWithPath: $0) }
    }

    // Get display preview text
    var displayPreview: String {
        switch contentType {
        case .text, .rtf, .html:
            return textContent?.prefix(100).trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        case .image:
            if let imageData = imageData {
                return "Image (\(ByteCountFormatter.string(fromByteCount: Int64(imageData.count), countStyle: .file)))"
            }
            return "Image"
        case .fileURL:
            if let fileURLs = fileURLs, !fileURLs.isEmpty {
                if fileURLs.count == 1 {
                    return URL(fileURLWithPath: fileURLs[0]).lastPathComponent
                } else {
                    return "\(fileURLs.count) files"
                }
            }
            return "File"
        case .url:
            return urlString ?? "URL"
        case .color:
            return "Color"
        case .pdf:
            return "PDF Document"
        case .multiple:
            return "Multiple items"
        case .unknown:
            return "Unknown content"
        }
    }
}
