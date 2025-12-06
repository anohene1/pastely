//
//  ClipboardMonitor.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import Foundation
import AppKit
import SwiftData

@Observable
class ClipboardMonitor {
    static var shared: ClipboardMonitor?
    
    private var timer: DispatchSourceTimer?
    private var lastChangeCount: Int
    private let pasteboard = NSPasteboard.general
    private let modelContext: ModelContext
    private let pollingInterval: TimeInterval = 0.5

    // Settings
    private var maxItems: Int
    private var excludePasswords: Bool = true

    // Diagnostics
    private var checkCount: Int = 0
    
    // Pause flag to prevent capturing our own paste operations
    private var isPaused: Bool = false

    init(modelContext: ModelContext, maxItems: Int = 500) {
        self.modelContext = modelContext
        self.lastChangeCount = pasteboard.changeCount
        self.maxItems = maxItems
        ClipboardMonitor.shared = self
    }
    
    /// Temporarily pause monitoring (e.g., when pasting from history)
    func pauseMonitoring() {
        isPaused = true
    }
    
    /// Resume monitoring after paste operation
    func resumeMonitoring() {
        // Update lastChangeCount to current so we don't capture what was just pasted
        lastChangeCount = pasteboard.changeCount
        isPaused = false
    }

    func startMonitoring() {
        stopMonitoring()

        // Create a dispatch timer (more reliable for background apps)
        let queue = DispatchQueue.global(qos: .userInitiated)
        let newTimer = DispatchSource.makeTimerSource(queue: queue)

        newTimer.schedule(
            deadline: .now(),
            repeating: pollingInterval,
            leeway: .milliseconds(100)
        )

        newTimer.setEventHandler { [weak self] in
            DispatchQueue.main.async {
                self?.checkClipboard()
            }
        }

        self.timer = newTimer
        newTimer.resume()

        // Run immediately once
        checkClipboard()
    }

    func stopMonitoring() {
        timer?.cancel()
        timer = nil
    }

    private func checkClipboard() {
        // Skip if monitoring is paused (during paste from history)
        guard !isPaused else { return }
        
        let currentChangeCount = pasteboard.changeCount

        // Heartbeat every 10 checks (about 5 seconds) to show timer is working
        checkCount += 1
        // Check if clipboard has changed
        guard currentChangeCount != lastChangeCount else {
            return
        }

        lastChangeCount = currentChangeCount

        // Get the source application
        let sourceApp = getSourceApplication()

        // Extract clipboard content
        extractClipboardContent(changeCount: currentChangeCount, sourceApp: sourceApp)
    }

    private func getSourceApplication() -> (name: String, bundleID: String?) {
        if let frontApp = NSWorkspace.shared.frontmostApplication {
            let appName = frontApp.localizedName ?? "Unknown"
            let bundleID = frontApp.bundleIdentifier
            return (appName, bundleID)
        }
        return ("Unknown", nil)
    }

    private func extractClipboardContent(changeCount: Int, sourceApp: (name: String, bundleID: String?)) {
        // Debug: Check what types are available
        if let types = pasteboard.types {
            print("📋 Available types: \(types.map { $0.rawValue })")
        }

        // Determine content type priority
        // Check for files first
        if let fileURLs = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !fileURLs.isEmpty {
            print("🗂 Found file URLs: \(fileURLs)")
            
            // Check if it's a single image file
            if fileURLs.count == 1, let imageURL = fileURLs.first, isImageFile(imageURL) {
                // Load image file as image data
                if let imageData = try? Data(contentsOf: imageURL), let image = NSImage(data: imageData) {
                    saveClipboardItem(
                        contentType: .image,
                        changeCount: changeCount,
                        sourceApp: sourceApp,
                        imageData: image.pngData() ?? imageData
                    )
                    return
                }
            }
            
            // Otherwise save as file URL
            saveClipboardItem(
                contentType: .fileURL,
                changeCount: changeCount,
                sourceApp: sourceApp,
                fileURLs: fileURLs.map { $0.path }
            )
            return
        }

        // Check for images
        if let imageData = getImageData() {
            saveClipboardItem(
                contentType: .image,
                changeCount: changeCount,
                sourceApp: sourceApp,
                imageData: imageData
            )
            return
        }

        // Check for PDF
        if let pdfData = pasteboard.data(forType: .pdf) {
            saveClipboardItem(
                contentType: .pdf,
                changeCount: changeCount,
                sourceApp: sourceApp,
                pdfData: pdfData
            )
            return
        }

        // Check for URLs
        if let urlString = pasteboard.string(forType: .URL) {
            print("🔗 Found URL type: \(urlString)")
            saveClipboardItem(
                contentType: .url,
                changeCount: changeCount,
                sourceApp: sourceApp,
                textContent: urlString,
                urlString: urlString
            )
            return
        }

        // Check for color
        if let color = NSColor(from: pasteboard) {
            if let colorData = try? NSKeyedArchiver.archivedData(withRootObject: color, requiringSecureCoding: false) {
                saveClipboardItem(
                    contentType: .color,
                    changeCount: changeCount,
                    sourceApp: sourceApp,
                    textContent: color.hexString,
                    colorData: colorData
                )
                return
            }
        }

        // Check for HTML
        if let htmlString = pasteboard.string(forType: .html) {
            let plainText = pasteboard.string(forType: .string)
            saveClipboardItem(
                contentType: .html,
                changeCount: changeCount,
                sourceApp: sourceApp,
                textContent: plainText,
                htmlContent: htmlString
            )
            return
        }

        // Check for RTF
        if let rtfData = pasteboard.data(forType: .rtf) {
            let plainText = pasteboard.string(forType: .string)
            saveClipboardItem(
                contentType: .rtf,
                changeCount: changeCount,
                sourceApp: sourceApp,
                textContent: plainText,
                rtfData: rtfData
            )
            return
        }

        // Check for plain text
        if let text = pasteboard.string(forType: .string), !text.isEmpty {
            print("📝 Found text: \(text.prefix(100))")

            // Skip if it looks like a password (optional)
            if excludePasswords && looksLikePassword(text) {
                print("🔒 Skipped - looks like password")
                return
            }

            // Check if the text is a valid URL
            let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
            let isURL = isValidURL(trimmedText)
            print("🌐 Is valid URL? \(isURL)")

            if isURL {
                print("✅ Saving as URL: \(trimmedText)")
                saveClipboardItem(
                    contentType: .url,
                    changeCount: changeCount,
                    sourceApp: sourceApp,
                    textContent: trimmedText,
                    urlString: trimmedText
                )
                return
            }

            print("💬 Saving as plain text")
            saveClipboardItem(
                contentType: .text,
                changeCount: changeCount,
                sourceApp: sourceApp,
                textContent: text
            )
            return
        }

        // Unknown type
        saveClipboardItem(
            contentType: .unknown,
            changeCount: changeCount,
            sourceApp: sourceApp
        )
    }

    private func getImageData() -> Data? {
        // Try different image types
        if let tiffData = pasteboard.data(forType: .tiff),
           let image = NSImage(data: tiffData) {
            // Convert to PNG for better storage
            return image.pngData()
        }

        if let pngData = pasteboard.data(forType: .png) {
            return pngData
        }

        if let imageData = pasteboard.data(forType: NSPasteboard.PasteboardType("public.image")) {
            return imageData
        }

        return nil
    }

    private func saveClipboardItem(
        contentType: ClipboardContentType,
        changeCount: Int,
        sourceApp: (name: String, bundleID: String?),
        textContent: String? = nil,
        rtfData: Data? = nil,
        htmlContent: String? = nil,
        imageData: Data? = nil,
        fileURLs: [String]? = nil,
        urlString: String? = nil,
        colorData: Data? = nil,
        pdfData: Data? = nil
    ) {
        let item = ClipboardItem(
            timestamp: Date(),
            contentType: contentType,
            changeCount: changeCount,
            textContent: textContent,
            rtfData: rtfData,
            htmlContent: htmlContent,
            imageData: imageData,
            fileURLs: fileURLs,
            urlString: urlString,
            colorData: colorData,
            pdfData: pdfData,
            sourceApplication: sourceApp.name,
            sourceAppBundleID: sourceApp.bundleID
        )

        modelContext.insert(item)

        do {
            try modelContext.save()
        } catch {
            // Failed to save clipboard item
        }
    }

    private func isImageFile(_ url: URL) -> Bool {
        let imageExtensions = ["png", "jpg", "jpeg", "gif", "bmp", "tiff", "tif", "heic", "heif", "webp", "svg"]
        let fileExtension = url.pathExtension.lowercased()
        return imageExtensions.contains(fileExtension)
    }
    
    private func isValidURL(_ text: String) -> Bool {
        // Check if the text is a valid URL
        guard let url = URL(string: text) else { return false }
        
        // Must have a scheme (http, https, etc.) and a host
        guard let scheme = url.scheme?.lowercased(),
              let host = url.host else { return false }
        
        // Common URL schemes
        let validSchemes = ["http", "https", "ftp", "ftps"]
        guard validSchemes.contains(scheme) else { return false }
        
        // Host should not be empty and should contain at least one dot (for domain)
        return !host.isEmpty && host.contains(".")
    }

    private func looksLikePassword(_ text: String) -> Bool {
        // Simple heuristic: if text is short, has no spaces, and contains mixed case + numbers/symbols
        let length = text.count
        guard length >= 8 && length <= 128 else { return false }

        let hasNoSpaces = !text.contains(" ")
        let hasUpperCase = text.rangeOfCharacter(from: .uppercaseLetters) != nil
        let hasLowerCase = text.rangeOfCharacter(from: .lowercaseLetters) != nil
        let hasDigits = text.rangeOfCharacter(from: .decimalDigits) != nil

        return hasNoSpaces && hasUpperCase && hasLowerCase && hasDigits
    }

    deinit {
        stopMonitoring()
    }
}

// Helper extensions
extension NSImage {
    func pngData() -> Data? {
        guard let tiffData = self.tiffRepresentation,
              let bitmapImage = NSBitmapImageRep(data: tiffData) else {
            return nil
        }
        return bitmapImage.representation(using: .png, properties: [:])
    }
}

extension NSColor {
    convenience init?(from pasteboard: NSPasteboard) {
        guard let colorData = pasteboard.data(forType: .color),
              let color = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: colorData) else {
            return nil
        }
        self.init(calibratedRed: color.redComponent, green: color.greenComponent, blue: color.blueComponent, alpha: color.alphaComponent)
    }

    var hexString: String {
        guard let rgbColor = self.usingColorSpace(.deviceRGB) else {
            return "#000000"
        }
        let red = Int(round(rgbColor.redComponent * 255))
        let green = Int(round(rgbColor.greenComponent * 255))
        let blue = Int(round(rgbColor.blueComponent * 255))
        return String(format: "#%02X%02X%02X", red, green, blue)
    }
}
