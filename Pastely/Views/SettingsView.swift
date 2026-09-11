//
//  SettingsView.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import AppKit
import OSLog
import ServiceManagement
import SwiftData
import SwiftUI

struct SettingsView: View {
  private enum SettingsDestination: String, CaseIterable, Identifiable {
    case general
    case history
    case appearance
    case about

    var id: Self { self }

    var title: String {
      switch self {
      case .general: "General"
      case .history: "History"
      case .appearance: "Appearance"
      case .about: "About"
      }
    }

    var systemImage: String {
      switch self {
      case .general: "gearshape"
      case .history: "clock.arrow.circlepath"
      case .appearance: "paintbrush"
      case .about: "info.circle"
      }
    }

    var color: Color {
      switch self {
      case .general: .gray
      case .history: .blue
      case .appearance: .orange
      case .about: .purple
      }
    }

  }

  @Environment(\.modelContext) private var modelContext
  @Query private var allItems: [ClipboardItem]
  @State private var selectedDestination: SettingsDestination = .appearance
  @State private var historyShortcut = KeyboardShortcut.defaultHistoryShortcut
  @State private var isRecordingShortcut = false
  @State private var shortcutError: String?

  @AppStorage(AppPreferenceKey.maxHistoryItems)
  private var maxHistoryItems: Int = 500
  @AppStorage(AppPreferenceKey.autoDeleteDays)
  private var autoDeleteDays: Int = 0
  @AppStorage(AppPreferenceKey.launchAtLogin)
  private var launchAtLogin = false
  @AppStorage(AppPreferenceKey.rememberHistorySearch)
  private var rememberHistorySearch = false
  @AppStorage(AppPreferenceKey.rememberHistoryScrollPosition)
  private var rememberHistoryScrollPosition = false
  @AppStorage(AppPreferenceKey.historyWindowPosition)
  private var historyWindowPosition = HistoryWindowPosition.bottom.rawValue
  @AppStorage(AppPreferenceKey.historyWindowAnimation)
  private var historyWindowAnimation = HistoryWindowAnimation.scale.rawValue
  @AppStorage(AppPreferenceKey.historyWindowStyle)
  private var historyWindowStyle = HistoryWindowStyle.floating.rawValue
  @AppStorage(AppPreferenceKey.translucentCards)
  private var translucentCards = true
  @AppStorage(AppPreferenceKey.containedUsesGlass)
  private var containedUsesGlass = false
  @AppStorage(AppPreferenceKey.showFullLinkURL)
  private var showFullLinkURL = false
  @AppStorage(AppPreferenceKey.excludePasswords)
  private var excludePasswords = true

  private var styleFooterText: String {
    var text =
      "Contained keeps the panel on its own surface. Ambient blends it into the desktop."
    if #available(macOS 26.0, *), selectedWindowStyle == .floating {
      text +=
        " Clear Liquid Glass lets what's behind the panel show through; off keeps the standard material."
    }
    return text
  }

  var body: some View {
    NavigationSplitView {
      List(selection: $selectedDestination) {
        ForEach(SettingsDestination.allCases) { destination in
          Label {
            Text(destination.title)
          } icon: {
            Image(systemName: destination.systemImage)
              .font(.system(size: 11, weight: .semibold))
              .foregroundStyle(.white)
              .frame(width: 22, height: 22)
              .background(
                destination.color.gradient,
                in: RoundedRectangle(cornerRadius: 5, style: .continuous)
              )
          }
          .tag(destination)
        }
      }
      .navigationTitle("Pastely")
      .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 220)
    } detail: {
      selectedSettingsPage
    }
    .navigationSplitViewStyle(.balanced)
    // Not a fixed size: that leaves the split view smaller than the
    // window, so the sidebar floats inside with a margin and a corner
    // radius of its own instead of meeting the window edge.
    .frame(
      minWidth: 860,
      idealWidth: 860,
      minHeight: 640,
      idealHeight: 640
    )
    .onAppear {
      dismissHistoryWindow()
    }
    .onChange(of: historyWindowStyle) { _, _ in
      dismissHistoryWindow()
    }
    .onChange(of: historyWindowPosition) { _, _ in
      dismissHistoryWindow()
    }
  }

  @ViewBuilder
  private var selectedSettingsPage: some View {
    switch selectedDestination {
    case .general:
      generalSettings
    case .history:
      historySettings
    case .appearance:
      appearanceSettings
    case .about:
      aboutSettings
    }
  }

  private var generalSettings: some View {
    Form {
      Section {
        Toggle("Launch Pastely at login", isOn: $launchAtLogin)
          .onChange(of: launchAtLogin) { _, newValue in
            setLaunchAtLogin(enabled: newValue)
          }
      } header: {
        Text("Startup")
      } footer: {
        Text("Pastely starts quietly in the menu bar.")
      }

      Section {
        HStack {
          Text("Show clipboard history")

          Spacer()

          Button {
            shortcutError = nil
            isRecordingShortcut = true
          } label: {
            Text(
              isRecordingShortcut
                ? "Type shortcut…"
                : historyShortcut.displayName
            )
            .fontDesign(.monospaced)
            .frame(minWidth: 92)
          }
          .buttonStyle(.bordered)

          Button("Restore Default") {
            applyShortcut(.defaultHistoryShortcut)
          }
          .disabled(
            historyShortcut == .defaultHistoryShortcut
              || isRecordingShortcut
          )
        }

        if let shortcutError {
          Text(shortcutError)
            .font(.caption)
            .foregroundStyle(.red)
        }
      } header: {
        Text("Keyboard Shortcut")
      } footer: {
        Text(
          isRecordingShortcut
            ? "Press a shortcut with at least one modifier, or Escape to cancel."
            : "Use this shortcut from anywhere to show or hide clipboard history."
        )
      }
    }
    .formStyle(.grouped)
    .navigationTitle("General")
    .background {
      ShortcutRecorderCaptureView(
        isRecording: isRecordingShortcut,
        onCapture: { shortcut in
          isRecordingShortcut = false
          applyShortcut(shortcut)
        },
        onCancel: {
          isRecordingShortcut = false
          shortcutError = nil
        },
        onInvalid: {
          shortcutError =
            "Include Command, Option, Control, or Shift."
        }
      )
      .frame(width: 0, height: 0)
    }
    .onAppear {
      checkLaunchAtLoginStatus()
      historyShortcut = AppPreferences.historyShortcut()
    }
    .onDisappear {
      isRecordingShortcut = false
    }
  }

  private var historySettings: some View {
    Form {
      Section("History Limits") {
        SettingsSliderRow(
          title: "Maximum items",
          value: "\(maxHistoryItems)",
          range: 50...10000,
          step: 50,
          selection: Binding(
            get: { Double(maxHistoryItems) },
            set: { maxHistoryItems = Int($0) }
          )
        )

        SettingsSliderRow(
          title: "Auto-delete",
          value: autoDeleteDays == 0 ? "Never" : "\(autoDeleteDays) days",
          range: 0...365,
          step: 1,
          selection: Binding(
            get: { Double(autoDeleteDays) },
            set: { autoDeleteDays = Int($0) }
          )
        )
      }

      Section {
        Toggle("Remember search query", isOn: $rememberHistorySearch)
        Toggle("Remember scroll position", isOn: $rememberHistoryScrollPosition)
      } header: {
        Text("Restore State")
      } footer: {
        Text("Disabled options reset each time the history panel opens.")
      }

      Section {
        Toggle("Skip passwords", isOn: $excludePasswords)
      } header: {
        Text("Privacy")
      } footer: {
        Text(
          "Keeps password-looking text out of history: no whitespace, mixed case, digits and a symbol. Turn this off to capture everything you copy, passwords included."
        )
      }

      Section("Storage") {
        LabeledContent("Items", value: "\(allItems.count)")
        LabeledContent("Storage used", value: calculateStorageSize())

        Button(role: .destructive) {
          clearAllHistory()
        } label: {
          Label("Clear All History", systemImage: "trash")
        }
      }
    }
    .formStyle(.grouped)
    .navigationTitle("History")
  }

  private var appearanceSettings: some View {
    Form {
      Section {
        HStack(spacing: 12) {
          ForEach(HistoryWindowStyle.allCases) { style in
            VisualOptionButton(
              title: style.displayName,
              isSelected: historyWindowStyle == style.rawValue
            ) {
              historyWindowStyle = style.rawValue
            } preview: {
              HistoryPanelIllustration(
                style: style,
                position: selectedWindowPosition
              )
            }
          }
        }
        if #available(macOS 26.0, *),
          selectedWindowStyle == .floating
        {
          Toggle("Clear Liquid Glass", isOn: $containedUsesGlass)
        }
      } header: {
        Text("Style")
      } footer: {
        Text(styleFooterText)
      }

      Section("Position") {
        HStack(spacing: 12) {
          ForEach(HistoryWindowPosition.allCases) { position in
            VisualOptionButton(
              title: position.displayName,
              isSelected: historyWindowPosition == position.rawValue
            ) {
              historyWindowPosition = position.rawValue
            } preview: {
              HistoryPanelIllustration(
                style: selectedWindowStyle,
                position: position
              )
            }
          }
        }
      }

      Section {
        Toggle("Translucent cards", isOn: $translucentCards)
        Toggle("Show full link URLs", isOn: $showFullLinkURL)
      } header: {
        Text("Cards")
      } footer: {
        Text(
          """
          Translucent cards pick up a little of what's behind them. Colours, \
          images and link previews with artwork always stay solid.

          Full link URLs show the whole address including its path, instead \
          of just the domain. Ones too long to fit fade out at the edge and \
          scroll while the card is hovered or selected.
          """
        )
      }

      Section("Motion") {
        Picker("Open and close with", selection: $historyWindowAnimation) {
          ForEach(HistoryWindowAnimation.allCases) { animation in
            Text(animation.displayName).tag(animation.rawValue)
          }
        }
        .pickerStyle(.segmented)
      }
    }
    .formStyle(.grouped)
    .navigationTitle("Appearance")
  }

  private var aboutSettings: some View {
    Form {
      Section {
        HStack(spacing: 16) {
          Image("PastelySettingsIcon")
            .resizable()
            .scaledToFit()
            .frame(width: 58, height: 58)
            .accessibilityHidden(true)

          VStack(alignment: .leading, spacing: 3) {
            Text("Pastely")
              .font(.title3.bold())
            Text("Version \(appVersion)")
              .foregroundStyle(.secondary)
          }
        }
      }

      Section("Status") {
        HStack {
          Label("Clipboard monitoring", systemImage: "checkmark.circle.fill")
            .foregroundStyle(.primary, .green)
          Spacer()
          Text("Active")
            .foregroundStyle(.secondary)
        }
      }
    }
    .formStyle(.grouped)
    .navigationTitle("About")
  }

  private var selectedWindowStyle: HistoryWindowStyle {
    HistoryWindowStyle(rawValue: historyWindowStyle) ?? .floating
  }

  private var appVersion: String {
    Bundle.main.object(
      forInfoDictionaryKey: "CFBundleShortVersionString"
    ) as? String ?? "—"
  }

  private var selectedWindowPosition: HistoryWindowPosition {
    HistoryWindowPosition(rawValue: historyWindowPosition) ?? .bottom
  }

  private func dismissHistoryWindow() {
    ClipboardHistoryWindowManager.shared.hideWindow(restorePreviousApp: false)
  }

  private func applyShortcut(_ shortcut: KeyboardShortcut) {
    guard KeyboardShortcutManager.shared.updateShortcut(shortcut) else {
      shortcutError =
        "That shortcut is unavailable. Choose a different combination."
      return
    }

    historyShortcut = shortcut
    shortcutError = nil
  }

  private func calculateStorageSize() -> String {
    var totalSize: Int64 = 0

    for item in allItems {
      if let imageData = item.imageData {
        totalSize += Int64(imageData.count)
      }
      if let rtfData = item.rtfData {
        totalSize += Int64(rtfData.count)
      }
      if let colorData = item.colorData {
        totalSize += Int64(colorData.count)
      }
      if let pdfData = item.pdfData {
        totalSize += Int64(pdfData.count)
      }
      if let text = item.textContent {
        totalSize += Int64(text.utf8.count)
      }
      if let html = item.htmlContent {
        totalSize += Int64(html.utf8.count)
      }
    }

    return ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
  }

  private func clearAllHistory() {
    withAnimation {
      for item in allItems {
        modelContext.delete(item)
      }
      try? modelContext.save()
    }
  }

  // Check actual system status to keep UI in sync
  private func checkLaunchAtLoginStatus() {
    if #available(macOS 13.0, *) {
      let status = SMAppService.mainApp.status
      if status == .enabled {
        launchAtLogin = true
      } else {
        launchAtLogin = false
      }
    }
  }

  private func setLaunchAtLogin(enabled: Bool) {
    if #available(macOS 13.0, *) {
      do {
        if enabled {
          if SMAppService.mainApp.status == .enabled {
            return
          }
          try SMAppService.mainApp.register()
        } else {
          if SMAppService.mainApp.status == .notRegistered {
            return
          }
          try SMAppService.mainApp.unregister()
        }
      } catch {
        AppLogger.lifecycle.error(
          "Failed to update launch at login: \(error)"
        )
        // Revert toggle if failed
        DispatchQueue.main.async {
          self.launchAtLogin = !enabled
        }
      }
    }
  }
}

#Preview {
  SettingsView()
    .modelContainer(for: ClipboardItem.self, inMemory: true)
}
