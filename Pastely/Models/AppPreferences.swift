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
}

struct HistoryWindowConfiguration: Equatable {
    var position: HistoryWindowPosition
    var animation: HistoryWindowAnimation
    var style: HistoryWindowStyle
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
            AppPreferenceKey.historyWindowStyle: HistoryWindowStyle.floating.rawValue
        ])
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
