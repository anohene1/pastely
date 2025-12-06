//
//  ClipboardHistoryWindow.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import AppKit
import SwiftUI

// Notification for window events
extension Notification.Name {
    static let clipboardHistoryWindowDidShow = Notification.Name("clipboardHistoryWindowDidShow")
}

class ClipboardHistoryWindow: NSPanel {
    private var clickOutsideMonitor: Any?
    private var escapeMonitor: Any?
    private var previousApp: NSRunningApplication?
    var onWindowClosed: (() -> Void)?

    init() {
        // Initialize off-screen - we'll position it in show()
        // Using NSPanel to receive keyboard input without deactivating previous window
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
            styleMask: [.borderless, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        // Panel configuration - becomes key without making previous window lose visual focus
        self.isOpaque = false
        self.backgroundColor = .clear
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        self.isMovableByWindowBackground = false
        self.hasShadow = true
        self.animationBehavior = .none
        self.hidesOnDeactivate = false

        // CRITICAL: These settings allow panel to become key without deactivating the app
        self.isFloatingPanel = false // Disable this so we can set level manually
        self.becomesKeyOnlyIfNeeded = false // Always become key when shown

        // Set level AFTER isFloatingPanel to ensure it sticks
        self.level = .screenSaver // Highest level to appear above everything including dock

        // Ensure content view is layer-backed for smooth animations
        self.contentView?.wantsLayer = true

        // Keep window hidden initially
        self.orderOut(nil)
    }

    override var canBecomeKey: Bool {
        return true
    }

    override var canBecomeMain: Bool {
        return false
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Intercept escape at the window level before responder chain
        if event.keyCode == 53 { // Escape key
            hide()
            return true // Event handled
        }
        return super.performKeyEquivalent(with: event)
    }

    func show() {
        // Save the currently active application before we show our window
        previousApp = NSWorkspace.shared.frontmostApplication

        // Get the screen where the mouse cursor is located
        let mouseLocation = NSEvent.mouseLocation
        let currentScreen = NSScreen.screens.first { screen in
            screen.frame.contains(mouseLocation)
        } ?? NSScreen.main

        guard let screenFrame = currentScreen?.frame else { return }

        let windowWidth: CGFloat = screenFrame.width - 20 // 10px padding on each side
        let windowHeight: CGFloat = 310
        let xPosition = screenFrame.origin.x + 10
        let yPosition = screenFrame.origin.y + 10
        let finalFrame = NSRect(x: xPosition, y: yPosition, width: windowWidth, height: windowHeight)

        // Set final position while hidden
        self.setFrame(finalFrame, display: false, animate: false)
        self.alphaValue = 0.0

        // Set up content view for animation
        guard let contentView = self.contentView, let layer = contentView.layer else { return }

        // Set anchor point to center for scaling
        layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        layer.position = CGPoint(x: contentView.bounds.midX, y: contentView.bounds.midY)

        // Set initial scale (larger)
        let startScale = CATransform3DMakeScale(1.15, 1.15, 1.0)
        layer.transform = startScale

        // Show window (transparent and scaled up)
        self.makeKeyAndOrderFront(nil)

        // Create spring animation for scale (spring down from large to normal)
        let springAnimation = CASpringAnimation(keyPath: "transform")
        springAnimation.fromValue = NSValue(caTransform3D: startScale)
        springAnimation.toValue = NSValue(caTransform3D: CATransform3DIdentity)
        springAnimation.mass = 1.0
        springAnimation.stiffness = 300.0
        springAnimation.damping = 23.0
        springAnimation.initialVelocity = 0.0
        springAnimation.duration = springAnimation.settlingDuration
        springAnimation.fillMode = .forwards
        springAnimation.isRemovedOnCompletion = false

        // Apply animations
        layer.add(springAnimation, forKey: "springScale")
        self.animator().alphaValue = 1.0

        // Set final values
        layer.transform = CATransform3DIdentity

        // Start monitoring for events
        startEventMonitoring()

        // Notify that window is shown so views can reset their state
        NotificationCenter.default.post(name: .clipboardHistoryWindowDidShow, object: nil)
    }

    func hide() {
        hideWithCompletion(completion: nil)
    }
    
    func hideAndPaste(completion: @escaping () -> Void) {
        hideWithCompletion(completion: completion)
    }

    private func hideWithCompletion(completion: (() -> Void)?) {
        // Notify listener that window is closing
        onWindowClosed?()

        stopEventMonitoring()

        guard let contentView = self.contentView, let layer = contentView.layer else {
            self.orderOut(nil)
            completion?()
            return
        }

        // Create spring animation for scale up (normal to larger)
        let endScale = CATransform3DMakeScale(1.15, 1.15, 1.0)
        let springAnimation = CASpringAnimation(keyPath: "transform")
        springAnimation.fromValue = NSValue(caTransform3D: CATransform3DIdentity)
        springAnimation.toValue = NSValue(caTransform3D: endScale)
        springAnimation.mass = 1.0
        springAnimation.stiffness = 400.0
        springAnimation.damping = 30.0
        springAnimation.initialVelocity = 0.0
        springAnimation.duration = 0.2
        springAnimation.fillMode = .forwards
        springAnimation.isRemovedOnCompletion = false

        // Apply animation
        layer.add(springAnimation, forKey: "springScaleUp")
        layer.transform = endScale

        // Fade out
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            self.animator().alphaValue = 0.0
        }, completionHandler: {
            self.orderOut(nil)

            // Reset transform for next show
            layer.removeAllAnimations()
            layer.transform = CATransform3DIdentity

            // Restore focus to the previously active application
            if let previousApp = self.previousApp {
                previousApp.activate(options: [])
            }

            // Give a moment for focus to fully transfer, then call completion
            if let completion = completion {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    completion()
                }
            }
        })
    }

    private func startEventMonitoring() {
        stopEventMonitoring()

        // Monitor for clicks outside the window
        clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self = self else { return }

            // Get click location in screen coordinates
            let clickLocation = event.locationInWindow

            // Check if click is outside window
            if !self.frame.contains(clickLocation) {
                self.hide()
            }
        }

        // Global monitor for escape key (works even when other views have focus)
        escapeMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self = self else { return }

            if event.keyCode == 53 { // Escape key
                self.hide()
            }
        }
    }

    private func stopEventMonitoring() {
        if let monitor = clickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
            clickOutsideMonitor = nil
        }

        if let monitor = escapeMonitor {
            NSEvent.removeMonitor(monitor)
            escapeMonitor = nil
        }
    }

    deinit {
        stopEventMonitoring()
    }
}

// SwiftUI wrapper for the window
struct ClipboardHistoryWindowView: NSViewRepresentable {
    let onEscape: () -> Void

    func makeNSView(context: Context) -> NSView {
        let view = KeyEventHandlingView()
        view.onEscape = onEscape
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

class KeyEventHandlingView: NSView {
    var onEscape: (() -> Void)?

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape key
            onEscape?()
        } else {
            super.keyDown(with: event)
        }
    }
}
