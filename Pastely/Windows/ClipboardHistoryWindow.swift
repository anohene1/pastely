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

enum HistoryWindowPresentationState {
    case hidden
    case showing
    case visible
    case hiding
}

class ClipboardHistoryWindow: NSPanel {
    private var clickOutsideMonitor: Any?
    private var escapeMonitor: Any?
    private var previousApp: NSRunningApplication?
    private var restingFrame: NSRect?
    private var activePosition = HistoryWindowPosition.bottom
    private var activeAnimation = HistoryWindowAnimation.scale
    private var activeStyle = HistoryWindowStyle.floating
    private var restoresPreviousAppAfterHiding = true
    private var transitionGeneration = 0
    private(set) var presentationState = HistoryWindowPresentationState.hidden

    var shouldHideOnToggle: Bool {
        presentationState == .showing || presentationState == .visible
    }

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
        transitionGeneration += 1
        let generation = transitionGeneration
        resetVisualTransition()
        presentationState = .showing

        // Save the currently active application before we show our window
        previousApp = NSWorkspace.shared.frontmostApplication

        // Get the screen where the mouse cursor is located
        let mouseLocation = NSEvent.mouseLocation
        let currentScreen = NSScreen.screens.first { screen in
            screen.frame.contains(mouseLocation)
        } ?? NSScreen.main

        guard let currentScreen else {
            presentationState = .hidden
            return
        }
        let screenFrame = currentScreen.visibleFrame

        let configuration = AppPreferences.historyWindowConfiguration()
        activePosition = configuration.position
        activeAnimation = configuration.animation
        activeStyle = configuration.style
        self.hasShadow = activeStyle == .floating

        let finalFrame = windowFrame(
            for: activePosition,
            style: activeStyle,
            in: screenFrame
        )
        restingFrame = finalFrame
        self.alphaValue = 0.0

        switch activeAnimation {
        case .scale:
            showWithScaleAnimation(at: finalFrame, generation: generation)
        case .slide:
            showWithSlideAnimation(
                at: finalFrame,
                in: screenFrame,
                generation: generation
            )
        }

        // Start monitoring for events
        startEventMonitoring()

        // Notify that window is shown so views can reset their state
        NotificationCenter.default.post(name: .clipboardHistoryWindowDidShow, object: nil)
    }

    private func showWithScaleAnimation(
        at finalFrame: NSRect,
        generation: Int
    ) {
        self.setFrame(finalFrame, display: false, animate: false)

        guard let contentView = self.contentView, let layer = contentView.layer else {
            self.alphaValue = 1.0
            orderPanelFront()
            completeShowing(generation: generation)
            return
        }

        layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        layer.position = CGPoint(x: contentView.bounds.midX, y: contentView.bounds.midY)

        let startScale = CATransform3DMakeScale(1.15, 1.15, 1.0)
        layer.transform = startScale
        orderPanelFront()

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

        layer.add(springAnimation, forKey: "springScale")
        layer.transform = CATransform3DIdentity

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = min(springAnimation.settlingDuration, 0.3)
            self.animator().alphaValue = 1.0
        }, completionHandler: { [weak self] in
            self?.completeShowing(generation: generation)
        })
    }

    private func showWithSlideAnimation(
        at finalFrame: NSRect,
        in screenFrame: NSRect,
        generation: Int
    ) {
        let startFrame = offscreenFrame(
            from: finalFrame,
            toward: activePosition,
            in: screenFrame
        )

        self.setFrame(startFrame, display: false, animate: false)
        orderPanelFront()

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.18
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            self.animator().setFrame(finalFrame, display: true)
            self.animator().alphaValue = 1.0
        }, completionHandler: { [weak self] in
            self?.completeShowing(generation: generation)
        })
    }

    func hide(restorePreviousApp: Bool = true) {
        restoresPreviousAppAfterHiding = restorePreviousApp
        hideWithCompletion(completion: nil)
    }
    
    func hideAndPaste(completion: @escaping () -> Void) {
        restoresPreviousAppAfterHiding = true
        hideWithCompletion(completion: completion)
    }

    private func hideWithCompletion(completion: (() -> Void)?) {
        guard presentationState != .hidden else {
            completion?()
            return
        }
        guard presentationState != .hiding else { return }

        transitionGeneration += 1
        let generation = transitionGeneration
        presentationState = .hiding
        resetVisualTransition()

        stopEventMonitoring()

        switch activeAnimation {
        case .scale:
            hideWithScaleAnimation(
                generation: generation,
                completion: completion
            )
        case .slide:
            hideWithSlideAnimation(
                generation: generation,
                completion: completion
            )
        }
    }

    private func hideWithScaleAnimation(
        generation: Int,
        completion: (() -> Void)?
    ) {
        guard let contentView = self.contentView, let layer = contentView.layer else {
            finishHiding(generation: generation, completion: completion)
            return
        }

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

        layer.add(springAnimation, forKey: "springScaleUp")
        layer.transform = endScale

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            self.animator().alphaValue = 0.0
        }, completionHandler: {
            guard self.transitionGeneration == generation else { return }
            layer.removeAllAnimations()
            layer.transform = CATransform3DIdentity
            self.finishHiding(
                generation: generation,
                completion: completion
            )
        })
    }

    private func hideWithSlideAnimation(
        generation: Int,
        completion: (() -> Void)?
    ) {
        let screenFrame = self.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? self.frame
        let targetFrame = offscreenFrame(
            from: restingFrame ?? self.frame,
            toward: activePosition,
            in: screenFrame
        )

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            self.animator().setFrame(targetFrame, display: true)
            self.animator().alphaValue = 0.0
        }, completionHandler: {
            self.finishHiding(
                generation: generation,
                completion: completion
            )
        })
    }

    private func finishHiding(
        generation: Int,
        completion: (() -> Void)?
    ) {
        guard transitionGeneration == generation else { return }

        self.orderOut(nil)
        presentationState = .hidden

        if let restingFrame {
            self.setFrame(restingFrame, display: false, animate: false)
        }

        if restoresPreviousAppAfterHiding, let previousApp {
            previousApp.activate(options: [])
        }

        if let completion {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                completion()
            }
        }
    }

    func reconcilePresentationState() {
        if presentationState == .visible && !isVisible {
            resetAfterSystemEvent()
        }
    }

    func resetAfterSystemEvent() {
        transitionGeneration += 1
        stopEventMonitoring()
        resetVisualTransition()
        orderOut(nil)
        presentationState = .hidden
    }

    private func completeShowing(generation: Int) {
        guard transitionGeneration == generation else { return }
        presentationState = .visible
        alphaValue = 1
    }

    private func resetVisualTransition() {
        contentView?.layer?.removeAllAnimations()
        contentView?.layer?.transform = CATransform3DIdentity
    }

    private func orderPanelFront() {
        orderFrontRegardless()
        makeKeyAndOrderFront(nil)
    }

    private func windowFrame(
        for position: HistoryWindowPosition,
        style: HistoryWindowStyle,
        in screenFrame: NSRect
    ) -> NSRect {
        let outerPadding: CGFloat = style == .floating ? 10 : 0
        let preferredSideWidth: CGFloat = style == .edgePanel ? 480 : 340
        let sideWidth = min(
            preferredSideWidth,
            screenFrame.width - (outerPadding * 2)
        )
        let horizontalHeight: CGFloat = style == .edgePanel ? 430 : 310

        switch position {
        case .bottom:
            return NSRect(
                x: screenFrame.minX + outerPadding,
                y: screenFrame.minY + outerPadding,
                width: screenFrame.width - (outerPadding * 2),
                height: horizontalHeight
            )
        case .top:
            return NSRect(
                x: screenFrame.minX + outerPadding,
                y: screenFrame.maxY - horizontalHeight - outerPadding,
                width: screenFrame.width - (outerPadding * 2),
                height: horizontalHeight
            )
        case .left:
            return NSRect(
                x: screenFrame.minX + outerPadding,
                y: screenFrame.minY + outerPadding,
                width: sideWidth,
                height: screenFrame.height - (outerPadding * 2)
            )
        case .right:
            return NSRect(
                x: screenFrame.maxX - sideWidth - outerPadding,
                y: screenFrame.minY + outerPadding,
                width: sideWidth,
                height: screenFrame.height - (outerPadding * 2)
            )
        }
    }

    private func offscreenFrame(
        from frame: NSRect,
        toward position: HistoryWindowPosition,
        in screenFrame: NSRect
    ) -> NSRect {
        var offscreenFrame = frame

        switch position {
        case .bottom:
            offscreenFrame.origin.y = screenFrame.minY - frame.height
        case .top:
            offscreenFrame.origin.y = screenFrame.maxY
        case .left:
            offscreenFrame.origin.x = screenFrame.minX - frame.width
        case .right:
            offscreenFrame.origin.x = screenFrame.maxX
        }

        return offscreenFrame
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
