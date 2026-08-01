//
//  PastelyApp.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import SwiftData
import SwiftUI

@main
struct PastelyApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

  /// Identifier for the settings window, shared with whatever opens it.
  static let settingsWindowID = "settings"

  static let sharedModelContainer: ModelContainer = {
    let schema = Schema([
      ClipboardItem.self
    ])
    let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

    do {
      return try ModelContainer(for: schema, configurations: [modelConfiguration])
    } catch {
      fatalError("Could not create ModelContainer: \(error)")
    }
  }()

  var body: some Scene {
    // Present at launch so the settings window doesn't have to be.
    // Not inserted, because the status bar item is StatusBarManager's:
    // it tells a left click (toggle history) from a right click (menu),
    // which MenuBarExtra can't express.
    MenuBarExtra(
      "Pastely",
      systemImage: "doc.on.clipboard",
      isInserted: .constant(false)
    ) {
      EmptyView()
    }

    settingsWindow
  }

  /// A Window, not Settings: settings windows can't miniaturize and put
  /// the sidebar toggle mid-sidebar rather than at its trailing edge.
  ///
  /// macOS 15 added `defaultLaunchBehavior(.suppressed)`, which states
  /// the intent directly, but `SceneBuilder` has no `buildEither`, so it
  /// cannot be applied behind an availability check while the app still
  /// supports macOS 14. Raise the floor to 15 and this becomes a
  /// one-line modifier — and the MenuBarExtra above stops being load
  /// bearing for launch behaviour.
  private var settingsWindow: some Scene {
    Window("Settings", id: PastelyApp.settingsWindowID) {
      SettingsView()
        .modelContainer(PastelyApp.sharedModelContainer)
        .environment(\.modelContext, PastelyApp.sharedModelContainer.mainContext)
    }
  }
}
