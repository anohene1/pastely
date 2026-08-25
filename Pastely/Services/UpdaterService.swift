//
//  UpdaterService.swift
//  Pastely
//

import AppKit
import OSLog

/// Tells the user when a newer Pastely has been released, and sends them to
/// the download page.
///
/// Deliberately not a self-installing updater. Replacing the app bundle in
/// place needs a Developer ID signature — macOS keys the Accessibility grant
/// to the code signature, so an update signed by a different identity would
/// silently revoke Pastely's permission to paste. Until there is a
/// distribution certificate to sign with, noticing the update is the part
/// worth automating; the drag to Applications is not the part people fail at.
@MainActor
final class UpdaterService {
  static let shared = UpdaterService()

  private static let latestReleaseAPI = URL(
    string: "https://api.github.com/repos/anohene1/pastely/releases/latest"
  )!
  private static let releasesPage = URL(
    string: "https://github.com/anohene1/pastely/releases/latest"
  )!
  private static let checkInterval: TimeInterval = 60 * 60 * 24

  private var timer: Timer?
  private var isChecking = false

  /// Set when the published release is newer than what is running.
  private(set) var availableVersion: String?

  var updateIsAvailable: Bool { availableVersion != nil }

  var currentVersion: String {
    Bundle.main.object(
      forInfoDictionaryKey: "CFBundleShortVersionString"
    ) as? String ?? "0"
  }

  private init() {}

  func start() {
    check(userInitiated: false)

    timer = Timer.scheduledTimer(
      withTimeInterval: Self.checkInterval,
      repeats: true
    ) { _ in
      Task { @MainActor in
        UpdaterService.shared.check(userInitiated: false)
      }
    }
  }

  func openDownloadPage() {
    NSWorkspace.shared.open(Self.releasesPage)
  }

  /// - Parameter userInitiated: when true the result is reported either way,
  ///   because silence after clicking a menu item reads as a broken button.
  func check(userInitiated: Bool) {
    guard !isChecking else { return }
    isChecking = true

    Task {
      let latest = await Self.fetchLatestVersion()
      isChecking = false

      guard let latest else {
        if userInitiated { presentCheckFailed() }
        return
      }

      let isNewer = Self.compare(latest, isNewerThan: currentVersion)
      availableVersion = isNewer ? latest : nil
      NotificationCenter.default.post(
        name: .updateAvailabilityDidChange,
        object: nil
      )

      if userInitiated {
        isNewer ? presentUpdateAvailable(latest) : presentUpToDate()
      }
    }
  }

  private static func fetchLatestVersion() async -> String? {
    var request = URLRequest(url: latestReleaseAPI)
    request.timeoutInterval = 15
    // Unauthenticated GitHub API access is rate limited per IP. One check a
    // day plus one at launch sits far under the limit.
    request.setValue(
      "application/vnd.github+json",
      forHTTPHeaderField: "Accept"
    )

    do {
      let (data, response) = try await URLSession.shared.data(for: request)
      guard let http = response as? HTTPURLResponse, http.statusCode == 200
      else {
        AppLogger.lifecycle.error(
          "Update check returned an unexpected response"
        )
        return nil
      }

      let payload = try JSONDecoder().decode(Release.self, from: data)
      guard !payload.draft, !payload.prerelease else { return nil }

      // Tags are conventionally "v1.2.0"; the plist version is not.
      var tag = payload.tagName
      if tag.hasPrefix("v") { tag.removeFirst() }
      return tag.isEmpty ? nil : tag
    } catch {
      AppLogger.lifecycle.error(
        "Update check failed: \(error.localizedDescription, privacy: .public)"
      )
      return nil
    }
  }

  /// Numeric component-wise comparison. A plain string compare would rank
  /// "1.10" below "1.9".
  static func compare(_ lhs: String, isNewerThan rhs: String) -> Bool {
    let left = lhs.split(separator: ".").map { Int($0) ?? 0 }
    let right = rhs.split(separator: ".").map { Int($0) ?? 0 }

    for index in 0..<max(left.count, right.count) {
      let l = index < left.count ? left[index] : 0
      let r = index < right.count ? right[index] : 0
      if l != r { return l > r }
    }
    return false
  }

  private struct Release: Decodable {
    let tagName: String
    let draft: Bool
    let prerelease: Bool

    enum CodingKeys: String, CodingKey {
      case tagName = "tag_name"
      case draft
      case prerelease
    }
  }

  // MARK: - Alerts

  private func presentUpdateAvailable(_ version: String) {
    NSApp.activate(ignoringOtherApps: true)
    let alert = NSAlert()
    alert.messageText = "Pastely \(version) is available"
    alert.informativeText =
      "You are running \(currentVersion). Open the download page?"
    alert.addButton(withTitle: "Download")
    alert.addButton(withTitle: "Later")
    if alert.runModal() == .alertFirstButtonReturn {
      openDownloadPage()
    }
  }

  private func presentUpToDate() {
    NSApp.activate(ignoringOtherApps: true)
    let alert = NSAlert()
    alert.messageText = "Pastely is up to date"
    alert.informativeText = "You are running \(currentVersion)."
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }

  private func presentCheckFailed() {
    NSApp.activate(ignoringOtherApps: true)
    let alert = NSAlert()
    alert.messageText = "Could not check for updates"
    alert.informativeText =
      "Pastely could not reach GitHub. Check your connection and try again."
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }
}

extension Notification.Name {
  static let updateAvailabilityDidChange = Notification.Name(
    "updateAvailabilityDidChange"
  )
}
