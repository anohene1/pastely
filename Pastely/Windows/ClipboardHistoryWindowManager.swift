//
//  ClipboardHistoryWindowManager.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import AppKit
import OSLog
import SwiftUI
import SwiftData

@Observable
final class ClipboardHistoryWindowManager {
    static let shared = ClipboardHistoryWindowManager()

    private var window: ClipboardHistoryWindow?
    private var hostingView: NSHostingView<AnyView>?
    private var modelContainer: ModelContainer?

    var isVisible: Bool {
        window?.shouldHideOnToggle ?? false
    }

    private init() {}

    func setup(with modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
        createWindowIfNeeded()
    }

    private func createWindowIfNeeded() {
        guard window == nil, let modelContainer else { return }

        let window = ClipboardHistoryWindow()
        self.window = window

        let contentView = ClipboardHistoryView(
            onDismiss: { [weak self] in
                self?.hideWindow()
            }
        )
        .modelContainer(modelContainer)
        .environment(\.modelContext, modelContainer.mainContext)

        let hostingView = NSHostingView(rootView: AnyView(contentView))
        hostingView.frame = window.contentView?.bounds ?? .zero
        hostingView.autoresizingMask = [.width, .height]
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor

        window.contentView?.addSubview(hostingView)
        self.hostingView = hostingView
    }

    func toggleWindow() {
        createWindowIfNeeded()
        window?.reconcilePresentationState()

        if window?.shouldHideOnToggle == true {
            hideWindow()
        } else {
            showWindow()
        }
    }

    func showWindow() {
        createWindowIfNeeded()
        guard let window else {
            AppLogger.lifecycle.error(
                "History window could not be created before presentation"
            )
            return
        }

        window.show()
    }

    func hideWindow(restorePreviousApp: Bool = true) {
        guard let window else { return }
        window.hide(restorePreviousApp: restorePreviousApp)
    }
    
    func hideWindowAndPaste(completion: @escaping () -> Void) {
        guard let window = window else { 
            completion()
            return 
        }
        window.hideAndPaste(completion: completion)
    }

    func recoverAfterSystemEvent() {
        window?.resetAfterSystemEvent()
    }
}
