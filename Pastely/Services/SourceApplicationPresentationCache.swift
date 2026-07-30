//
//  SourceApplicationPresentationCache.swift
//  Pastely
//

import AppKit
import SwiftUI

@MainActor
final class SourceApplicationPresentationCache {
    static let shared = SourceApplicationPresentationCache()

    private final class ColorBox: NSObject {
        let color: Color

        init(_ color: Color) {
            self.color = color
        }
    }

    private let iconCache = NSCache<NSString, NSImage>()
    private let colorCache = NSCache<NSString, ColorBox>()

    private init() {
        iconCache.countLimit = 100
        colorCache.countLimit = 100
    }

    func icon(for bundleIdentifier: String) -> NSImage? {
        let key = bundleIdentifier as NSString

        if let cachedIcon = iconCache.object(forKey: key) {
            return cachedIcon
        }

        guard let applicationURL = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: bundleIdentifier
        ) else {
            return nil
        }

        let icon = NSWorkspace.shared.icon(forFile: applicationURL.path)
        iconCache.setObject(icon, forKey: key)
        return icon
    }

    func dominantColor(for bundleIdentifier: String) -> Color? {
        colorCache.object(
            forKey: bundleIdentifier as NSString
        )?.color
    }

    func storeDominantColor(
        _ color: Color,
        for bundleIdentifier: String
    ) {
        colorCache.setObject(
            ColorBox(color),
            forKey: bundleIdentifier as NSString
        )
    }
}
