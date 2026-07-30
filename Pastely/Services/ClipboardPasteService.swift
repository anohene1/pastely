//
//  ClipboardPasteService.swift
//  Pastely
//

import AppKit
import OSLog
import SwiftData

@MainActor
final class ClipboardPasteService {
    private let pasteboard: NSPasteboard
    private let postPasteShortcut: () -> Void

    init(
        pasteboard: NSPasteboard = .general,
        postPasteShortcut: @escaping () -> Void = {
            let source = CGEventSource(stateID: .hidSystemState)
            let keyDown = CGEvent(
                keyboardEventSource: source,
                virtualKey: 9,
                keyDown: true
            )
            keyDown?.flags = .maskCommand

            let keyUp = CGEvent(
                keyboardEventSource: source,
                virtualKey: 9,
                keyDown: false
            )
            keyUp?.flags = .maskCommand

            keyDown?.post(tap: .cghidEventTap)
            keyUp?.post(tap: .cghidEventTap)
        }
    ) {
        self.pasteboard = pasteboard
        self.postPasteShortcut = postPasteShortcut
    }

    func paste(
        item: ClipboardItem,
        modelContext: ModelContext,
        using windowManager: ClipboardHistoryWindowManager
    ) {
        ClipboardMonitor.shared?.pauseMonitoring()

        guard write(item) else {
            ClipboardMonitor.shared?.resumeMonitoring()
            return
        }

        windowManager.hideWindowAndPaste { [weak self] in
            item.timestamp = Date()

            do {
                try modelContext.save()
            } catch {
                AppLogger.persistence.error(
                    "Failed to update pasted item timestamp: \(error)"
                )
            }

            self?.postPasteShortcut()

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                ClipboardMonitor.shared?.resumeMonitoring()
            }
        }
    }

    private func write(_ item: ClipboardItem) -> Bool {
        pasteboard.clearContents()

        switch item.contentType {
        case .text, .rtf, .html:
            var wroteContent = false

            if let text = item.textContent {
                wroteContent = pasteboard.setString(text, forType: .string)
                    || wroteContent
            }
            if let rtfData = item.rtfData {
                wroteContent = pasteboard.setData(rtfData, forType: .rtf)
                    || wroteContent
            }
            if let htmlContent = item.htmlContent {
                wroteContent = pasteboard.setString(
                    htmlContent,
                    forType: .html
                ) || wroteContent
            }
            return wroteContent

        case .image:
            guard let imageData = item.imageData,
                  let image = NSImage(data: imageData) else {
                return false
            }
            return pasteboard.writeObjects([image])

        case .fileURL:
            let urls = item.fileURLObjects
            guard !urls.isEmpty else { return false }
            return pasteboard.writeObjects(urls as [NSPasteboardWriting])

        case .url:
            guard let urlString = item.urlString else { return false }
            let wroteURL = pasteboard.setString(urlString, forType: .URL)
            let wroteText = pasteboard.setString(urlString, forType: .string)
            return wroteURL || wroteText

        case .color:
            guard let colorData = item.colorData else { return false }
            return pasteboard.setData(colorData, forType: .color)

        case .pdf:
            guard let pdfData = item.pdfData else { return false }
            return pasteboard.setData(pdfData, forType: .pdf)

        case .multiple, .unknown:
            return false
        }
    }
}
