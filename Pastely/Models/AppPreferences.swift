//
//  AppPreferences.swift
//  Pastely
//

import Foundation

enum AppPreferenceKey {
  static let maxHistoryItems = "maxHistoryItems"
  static let autoDeleteDays = "autoDeleteDays"
  static let launchAtLogin = "launchAtLogin"
  static let rememberHistorySearch = "rememberHistorySearch"
  static let rememberHistoryScrollPosition = "rememberHistoryScrollPosition"
  static let historyWindowPosition = "historyWindowPosition"
  static let historyWindowAnimation = "historyWindowAnimation"
  static let historyWindowStyle = "historyWindowStyle"
  static let translucentCards = "translucentCards"
  static let containedUsesGlass = "containedUsesGlass"
  static let showFullLinkURL = "showFullLinkURL"
  static let excludePasswords = "excludePasswords"
  static let historyShortcutKeyCode = "historyShortcutKeyCode"
  static let historyShortcutModifiers = "historyShortcutModifiers"
  static let historyShortcutKeyLabel = "historyShortcutKeyLabel"
}

enum AppPreferences {
  static func registerDefaults(in defaults: UserDefaults = .standard) {
    defaults.register(defaults: [
      AppPreferenceKey.maxHistoryItems: 500,
      AppPreferenceKey.autoDeleteDays: 0,
      AppPreferenceKey.launchAtLogin: false,
      AppPreferenceKey.rememberHistorySearch: false,
      AppPreferenceKey.rememberHistoryScrollPosition: false,
      AppPreferenceKey.historyWindowPosition: HistoryWindowPosition.bottom.rawValue,
      AppPreferenceKey.historyWindowAnimation: HistoryWindowAnimation.scale.rawValue,
      AppPreferenceKey.historyWindowStyle: HistoryWindowStyle.floating.rawValue,
      AppPreferenceKey.translucentCards: true,
      AppPreferenceKey.containedUsesGlass: false,
      AppPreferenceKey.showFullLinkURL: false,
      AppPreferenceKey.excludePasswords: true,
      AppPreferenceKey.historyShortcutKeyCode: Int(
        KeyboardShortcut.defaultHistoryShortcut.keyCode
      ),
      AppPreferenceKey.historyShortcutModifiers: Int(
        KeyboardShortcut.defaultHistoryShortcut.modifiers
      ),
      AppPreferenceKey.historyShortcutKeyLabel:
        KeyboardShortcut.defaultHistoryShortcut.keyLabel,
    ])
  }

  static func historyShortcut(
    from defaults: UserDefaults = .standard
  ) -> KeyboardShortcut {
    KeyboardShortcut(
      keyCode: UInt32(
        defaults.integer(forKey: AppPreferenceKey.historyShortcutKeyCode)
      ),
      modifiers: UInt32(
        defaults.integer(forKey: AppPreferenceKey.historyShortcutModifiers)
      ),
      keyLabel: defaults.string(
        forKey: AppPreferenceKey.historyShortcutKeyLabel
      ) ?? KeyboardShortcut.defaultHistoryShortcut.keyLabel
    )
  }

  static func setHistoryShortcut(
    _ shortcut: KeyboardShortcut,
    in defaults: UserDefaults = .standard
  ) {
    defaults.set(
      Int(shortcut.keyCode),
      forKey: AppPreferenceKey.historyShortcutKeyCode
    )
    defaults.set(
      Int(shortcut.modifiers),
      forKey: AppPreferenceKey.historyShortcutModifiers
    )
    defaults.set(
      shortcut.keyLabel,
      forKey: AppPreferenceKey.historyShortcutKeyLabel
    )
  }

  static func historyWindowConfiguration(
    from defaults: UserDefaults = .standard
  ) -> HistoryWindowConfiguration {
    HistoryWindowConfiguration(
      position: HistoryWindowPosition(
        rawValue: defaults.string(
          forKey: AppPreferenceKey.historyWindowPosition
        ) ?? ""
      ) ?? .bottom,
      animation: HistoryWindowAnimation(
        rawValue: defaults.string(
          forKey: AppPreferenceKey.historyWindowAnimation
        ) ?? ""
      ) ?? .scale,
      style: HistoryWindowStyle(
        rawValue: defaults.string(
          forKey: AppPreferenceKey.historyWindowStyle
        ) ?? ""
      ) ?? .floating
    )
  }
}
