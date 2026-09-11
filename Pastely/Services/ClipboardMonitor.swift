//
//  ClipboardMonitor.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import AppKit
import Foundation
import OSLog
import SwiftData

@Observable
class ClipboardMonitor {
  static var shared: ClipboardMonitor?

  private var timer: DispatchSourceTimer?
  private var lastChangeCount: Int
  private let pasteboard = NSPasteboard.general
  private let modelContext: ModelContext
  private let defaults: UserDefaults
  private let pollingInterval: TimeInterval = 0.2

  /// What a single look at the pasteboard produced.
  private enum CaptureOutcome {
    /// An item was written to history.
    case saved
    /// Real content was there and we deliberately passed on it.
    case skipped
    /// Nothing usable was on the pasteboard — possibly because the app
    /// that owns this change hasn't finished writing it yet.
    case empty
  }

  /// A change count we saw with an empty pasteboard and haven't given up
  /// on yet. `clearContents()` bumps the change count on its own, so an
  /// app that clears and then writes leaves a window in which the
  /// pasteboard is empty but already "changed". Committing the count
  /// there would lose the copy for good, so instead we hold it and look
  /// again on the next few ticks.
  private var pendingChangeCount: Int?
  private var pendingAttempts = 0
  private let maxPendingAttempts = 6

  // Pause flag to prevent capturing our own paste operations
  private var isPaused: Bool = false

  /// Pausing is always meant to be brief. If whoever paused us never
  /// resumes — a dropped completion somewhere in the window transition —
  /// the monitor would silently stop recording for the rest of the
  /// session, so every pause carries its own deadline.
  private var pauseWatchdog: DispatchWorkItem?
  private let maxPauseDuration: TimeInterval = 3

  /// Whether password-looking text is kept out of history.
  private var excludePasswords: Bool {
    defaults.bool(forKey: AppPreferenceKey.excludePasswords)
  }

  init(modelContext: ModelContext, defaults: UserDefaults = .standard) {
    self.modelContext = modelContext
    self.defaults = defaults
    self.lastChangeCount = pasteboard.changeCount
    ClipboardMonitor.shared = self
  }

  /// Temporarily pause monitoring (e.g., when pasting from history)
  func pauseMonitoring() {
    isPaused = true

    pauseWatchdog?.cancel()
    let watchdog = DispatchWorkItem { [weak self] in
      guard let self, self.isPaused else { return }
      AppLogger.clipboard.error(
        "Monitoring was still paused after \(self.maxPauseDuration, privacy: .public)s; resuming."
      )
      self.resumeMonitoring()
    }
    pauseWatchdog = watchdog
    DispatchQueue.main.asyncAfter(
      deadline: .now() + maxPauseDuration,
      execute: watchdog
    )
  }

  /// Resume monitoring after paste operation
  func resumeMonitoring() {
    pauseWatchdog?.cancel()
    pauseWatchdog = nil

    // Update lastChangeCount to current so we don't capture what was just pasted
    lastChangeCount = pasteboard.changeCount
    clearPending()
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

    // Check if clipboard has changed
    guard currentChangeCount != lastChangeCount else {
      return
    }

    // A change count we're already retrying stays uncommitted until it
    // either yields something or runs out of attempts. Anything newer
    // supersedes it.
    if let pending = pendingChangeCount, pending != currentChangeCount {
      commit(pending)
    }

    // Get the source application
    let sourceApp = getSourceApplication()

    // Extract clipboard content
    let outcome = extractClipboardContent(
      changeCount: currentChangeCount,
      sourceApp: sourceApp
    )

    switch outcome {
    case .saved, .skipped:
      commit(currentChangeCount)
    case .empty:
      awaitContent(for: currentChangeCount)
    }
  }

  /// Accept a change count as handled and stop looking at it.
  private func commit(_ changeCount: Int) {
    lastChangeCount = changeCount
    clearPending()
  }

  private func clearPending() {
    pendingChangeCount = nil
    pendingAttempts = 0
  }

  /// Hold an empty change count open for a few more ticks in case the
  /// owning app is still writing, then give up so genuinely unsupported
  /// content doesn't get re-read forever.
  private func awaitContent(for changeCount: Int) {
    if pendingChangeCount == changeCount {
      pendingAttempts += 1
    } else {
      pendingChangeCount = changeCount
      pendingAttempts = 1
    }

    guard pendingAttempts >= maxPendingAttempts else { return }

    AppLogger.clipboard.debug(
      """
      Gave up on change \(changeCount, privacy: .public) after \
      \(self.pendingAttempts, privacy: .public) attempts; types: \
      \(self.pasteboard.types?.map(\.rawValue).joined(separator: ",") ?? "none", privacy: .public)
      """
    )
    commit(changeCount)
  }

  private func getSourceApplication() -> (name: String, bundleID: String?) {
    if let frontApp = NSWorkspace.shared.frontmostApplication {
      let appName = frontApp.localizedName ?? "Unknown"
      let bundleID = frontApp.bundleIdentifier
      return (appName, bundleID)
    }
    return ("Unknown", nil)
  }

  @discardableResult
  private func extractClipboardContent(
    changeCount: Int, sourceApp: (name: String, bundleID: String?)
  ) -> CaptureOutcome {
    // Determine content type priority
    // Check for files first
    if let fileURLs = pasteboard.readObjects(
      forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
      !fileURLs.isEmpty
    {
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
          return .saved
        }
      }

      // Otherwise save as file URL
      saveClipboardItem(
        contentType: .fileURL,
        changeCount: changeCount,
        sourceApp: sourceApp,
        fileURLs: fileURLs.map { $0.path }
      )
      return .saved
    }

    // Check for images
    if let imageData = getImageData() {
      saveClipboardItem(
        contentType: .image,
        changeCount: changeCount,
        sourceApp: sourceApp,
        imageData: imageData
      )
      return .saved
    }

    // Check for PDF
    if let pdfData = pasteboard.data(forType: .pdf) {
      saveClipboardItem(
        contentType: .pdf,
        changeCount: changeCount,
        sourceApp: sourceApp,
        pdfData: pdfData
      )
      return .saved
    }

    // Check for URLs
    if let urlString = pasteboard.string(forType: .URL) {
      saveClipboardItem(
        contentType: .url,
        changeCount: changeCount,
        sourceApp: sourceApp,
        textContent: urlString,
        urlString: urlString
      )
      return .saved
    }

    // Check for color
    if let color = NSColor(from: pasteboard) {
      if let colorData = try? NSKeyedArchiver.archivedData(
        withRootObject: color, requiringSecureCoding: false)
      {
        saveClipboardItem(
          contentType: .color,
          changeCount: changeCount,
          sourceApp: sourceApp,
          textContent: color.hexString,
          colorData: colorData
        )
        return .saved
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
      return .saved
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
      return .saved
    }

    // Check for plain text
    if let text = pasteboard.string(forType: .string), !text.isEmpty {
      // Links are checked first: a URL can easily look like a password to
      // the heuristic below, and losing copied links to it is worse than
      // anything the filter buys.
      let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)

      if isValidURL(trimmedText) {
        saveClipboardItem(
          contentType: .url,
          changeCount: changeCount,
          sourceApp: sourceApp,
          textContent: trimmedText,
          urlString: trimmedText
        )
        return .saved
      }

      // Skip if it looks like a password (optional)
      if excludePasswords && looksLikePassword(trimmedText) {
        AppLogger.clipboard.debug(
          "Skipped password-shaped text from \(sourceApp.name, privacy: .public)."
        )
        return .skipped
      }

      saveClipboardItem(
        contentType: .text,
        changeCount: changeCount,
        sourceApp: sourceApp,
        textContent: text
      )
      return .saved
    }

    // Nothing usable. Either the owning app is mid-write, or this is a
    // representation we can't restore — the caller decides which by
    // looking again on the next few ticks.
    return .empty
  }

  private func getImageData() -> Data? {
    // Try different image types
    if let tiffData = pasteboard.data(forType: .tiff),
      let image = NSImage(data: tiffData)
    {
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
      modelContext.delete(item)
      AppLogger.persistence.error(
        "Failed to save clipboard item: \(error)"
      )
    }
  }

  private func isImageFile(_ url: URL) -> Bool {
    let imageExtensions = [
      "png", "jpg", "jpeg", "gif", "bmp", "tiff", "tif", "heic", "heif", "webp", "svg",
    ]
    let fileExtension = url.pathExtension.lowercased()
    return imageExtensions.contains(fileExtension)
  }

  private func isValidURL(_ text: String) -> Bool {
    // Check if the text is a valid URL
    guard let url = URL(string: text) else { return false }

    // Must have a scheme (http, https, etc.) and a host
    guard let scheme = url.scheme?.lowercased(),
      let host = url.host
    else { return false }

    // Common URL schemes
    let validSchemes = ["http", "https", "ftp", "ftps"]
    guard validSchemes.contains(scheme) else { return false }

    // Host should not be empty and should contain at least one dot (for domain)
    return !host.isEmpty && host.contains(".")
  }

  /// A deliberately narrow guess at "this is a password".
  ///
  /// The cost of a false positive is a copy that vanishes with no trace,
  /// so the bar is high: password length, no whitespace anywhere, mixed
  /// case, a digit *and* a symbol. Ordinary camel-cased text with numbers
  /// in it — `iPhone15Pro`, `orderId42X`, a commit SHA — is kept.
  private func looksLikePassword(_ text: String) -> Bool {
    let length = text.count
    guard length >= 8 && length <= 64 else { return false }

    let hasWhitespace =
      text.rangeOfCharacter(from: .whitespacesAndNewlines) != nil
    guard !hasWhitespace else { return false }

    let hasUpperCase = text.rangeOfCharacter(from: .uppercaseLetters) != nil
    let hasLowerCase = text.rangeOfCharacter(from: .lowercaseLetters) != nil
    let hasDigits = text.rangeOfCharacter(from: .decimalDigits) != nil
    let hasSymbol =
      text.rangeOfCharacter(from: CharacterSet.alphanumerics.inverted) != nil

    return hasUpperCase && hasLowerCase && hasDigits && hasSymbol
  }

  deinit {
    stopMonitoring()
  }
}
