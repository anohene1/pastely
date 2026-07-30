//
//  ClipboardHistoryWindowManager.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import AppKit
import SwiftUI
import SwiftData

@Observable
class ClipboardHistoryWindowManager {
    static let shared = ClipboardHistoryWindowManager()

    private var window: ClipboardHistoryWindow?
    private var hostingView: NSHostingView<AnyView>?
    var isVisible = false

    private init() {}

    func setup(with modelContainer: ModelContainer) {
        if window == nil {
            let window = ClipboardHistoryWindow()
            self.window = window

            // Create the SwiftUI view with model container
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
            
            // Listen for window close events to keep state in sync
            window.onWindowClosed = { [weak self] in
                self?.isVisible = false
            }
        }
    }

    func toggleWindow() {
        if isVisible {
            hideWindow()
        } else {
            showWindow()
        }
    }

    func showWindow() {
        guard let window = window else { return }
        window.show()
        isVisible = true
    }

    func hideWindow(restorePreviousApp: Bool = true) {
        guard isVisible, let window = window else { return }
        window.hide(restorePreviousApp: restorePreviousApp)
        isVisible = false
    }
    
    func hideWindowAndPaste(completion: @escaping () -> Void) {
        guard let window = window else { 
            completion()
            return 
        }
        window.hideAndPaste(completion: completion)
        isVisible = false
    }
}
