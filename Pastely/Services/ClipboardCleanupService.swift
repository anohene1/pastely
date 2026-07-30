//
//  ClipboardCleanupService.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import Foundation
import OSLog
import SwiftData

class ClipboardCleanupService {
    private let modelContext: ModelContext
    private var cleanupTimer: Timer?

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func startPeriodicCleanup() {
        // Run cleanup immediately
        performCleanup()

        // Schedule daily cleanup at 3 AM
        scheduleNextCleanup()
    }

    func stopPeriodicCleanup() {
        cleanupTimer?.invalidate()
        cleanupTimer = nil
    }

    func performCleanup() {
        let maxItems = UserDefaults.standard.integer(
            forKey: AppPreferenceKey.maxHistoryItems
        )
        let autoDeleteDays = UserDefaults.standard.integer(
            forKey: AppPreferenceKey.autoDeleteDays
        )

        // Set defaults if not configured
        let effectiveMaxItems = maxItems > 0 ? maxItems : 500

        do {
            // Fetch all items sorted by timestamp (oldest first)
            let descriptor = FetchDescriptor<ClipboardItem>(
                sortBy: [SortDescriptor(\.timestamp, order: .forward)]
            )

            let allItems = try modelContext.fetch(descriptor)

            var itemsToDelete: [ClipboardItem] = []

            // Delete items exceeding max count
            if allItems.count > effectiveMaxItems {
                let excessCount = allItems.count - effectiveMaxItems
                itemsToDelete.append(contentsOf: allItems.prefix(excessCount))
            }

            // Delete items older than specified days
            if autoDeleteDays > 0 {
                let cutoffDate = Calendar.current.date(byAdding: .day, value: -autoDeleteDays, to: Date()) ?? Date()
                let pendingDeletionIDs = Set(itemsToDelete.map(\.id))

                let oldItems = allItems.filter { item in
                    item.timestamp < cutoffDate
                        && !pendingDeletionIDs.contains(item.id)
                }

                itemsToDelete.append(contentsOf: oldItems)
            }

            // Delete items
            if !itemsToDelete.isEmpty {
                for item in itemsToDelete {
                    modelContext.delete(item)
                }

                try modelContext.save()
            }

        } catch {
            AppLogger.persistence.error(
                "Clipboard history cleanup failed: \(error)"
            )
        }
    }

    private func scheduleNextCleanup() {
        cleanupTimer?.invalidate()

        // Calculate next 3 AM
        let calendar = Calendar.current
        let now = Date()

        var components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: now)
        components.hour = 3
        components.minute = 0
        components.second = 0

        guard var nextCleanup = calendar.date(from: components) else { return }

        // If 3 AM has passed today, schedule for tomorrow
        if nextCleanup <= now {
            nextCleanup = calendar.date(byAdding: .day, value: 1, to: nextCleanup) ?? nextCleanup
        }

        let timeInterval = nextCleanup.timeIntervalSince(now)

        cleanupTimer = Timer.scheduledTimer(withTimeInterval: timeInterval, repeats: false) { [weak self] _ in
            self?.performCleanup()
            // Schedule next cleanup (tomorrow)
            self?.scheduleNextCleanup()
        }
    }

    deinit {
        stopPeriodicCleanup()
    }
}
