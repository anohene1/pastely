//
//  ClipboardHistoryWindow.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import AppKit
import OSLog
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
  private var activeSpaceObserver: NSObjectProtocol?
  private var activeSpaceDidChangeWhileShowing = false
  private var transitionGeneration = 0

  /// Callers waiting on the hide that is currently running. Held here
  /// rather than threaded through each animation so that a second hide
  /// arriving mid-transition rides along with the first instead of having
  /// its completion dropped on the floor — which used to leave the
  /// clipboard monitor paused for the rest of the session.
  private var pendingHideCompletions: [() -> Void] = []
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
    self.applySpaceCollectionBehavior()
    self.isMovableByWindowBackground = false
    self.hasShadow = true
    self.animationBehavior = .none
    self.hidesOnDeactivate = false

    // CRITICAL: These settings allow panel to become key without deactivating the app
    self.isFloatingPanel = false  // Disable this so we can set level manually
    self.becomesKeyOnlyIfNeeded = false  // Always become key when shown

    // Set level AFTER isFloatingPanel to ensure it sticks
    self.level = .screenSaver  // Highest level to appear above everything including dock

    // Ensure content view is layer-backed for smooth animations
    self.contentView?.wantsLayer = true

    // Keep window hidden initially
    self.orderOut(nil)

    observeActiveSpaceChanges()
  }

  override var canBecomeKey: Bool {
    return true
  }

  override var canBecomeMain: Bool {
    return false
  }

  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    // Intercept escape at the window level before responder chain
    if event.keyCode == 53 {  // Escape key
      hide()
      return true  // Event handled
    }
    return super.performKeyEquivalent(with: event)
  }

  func show() {
    discardHideCompletions()
    transitionGeneration += 1
    let generation = transitionGeneration
    resetVisualTransition()
    presentationState = .showing
    activeSpaceDidChangeWhileShowing = false

    // While the panel is ordered out, `isOnActiveSpace` still reports the Space
    // it is associated with, so a stale association is visible here - before
    // the user has been shown anything. Rebuild it now rather than letting the
    // panel surface on the wrong desktop and correcting afterwards.
    applySpaceCollectionBehavior()
    if !isOnActiveSpace {
      detachFromCurrentSpace()
    }

    // Save the currently active application before we show our window
    previousApp = NSWorkspace.shared.frontmostApplication

    guard let currentScreen = screenForPresentation() else {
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
      showWithSlideAnimation(at: finalFrame, generation: generation)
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

    NSAnimationContext.runAnimationGroup(
      { context in
        context.duration = min(springAnimation.settlingDuration, 0.3)
        self.animator().alphaValue = 1.0
      },
      completionHandler: { [weak self] in
        self?.completeShowing(generation: generation)
      })
  }

  private func showWithSlideAnimation(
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

    let offset = slideOffset(for: activePosition, in: finalFrame)
    let startTransform = CATransform3DMakeTranslation(offset.x, offset.y, 0)
    layer.transform = startTransform
    orderPanelFront()

    let slide = SlideTiming.animation(duration: SlideTiming.show)
    slide.fromValue = NSValue(caTransform3D: startTransform)
    slide.toValue = NSValue(caTransform3D: CATransform3DIdentity)

    layer.add(slide, forKey: "slideIn")
    layer.transform = CATransform3DIdentity

    NSAnimationContext.runAnimationGroup(
      { context in
        context.duration = SlideTiming.show
        context.timingFunction = CAMediaTimingFunction(name: .easeOut)
        self.animator().alphaValue = 1.0
      },
      completionHandler: { [weak self] in
        // The shadow is cast from the content silhouette, which was clipped
        // away for most of the slide. Recompute it now that the panel is whole.
        self?.invalidateShadow()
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

    if let completion {
      pendingHideCompletions.append(completion)
    }

    // A hide is already under way. This caller now rides along with it
    // and will be called when it lands.
    guard presentationState != .hiding else { return }

    transitionGeneration += 1
    let generation = transitionGeneration
    presentationState = .hiding
    resetVisualTransition()

    stopEventMonitoring()

    switch activeAnimation {
    case .scale:
      hideWithScaleAnimation(generation: generation)
    case .slide:
      hideWithSlideAnimation(generation: generation)
    }
  }

  /// Run everyone waiting on the hide that just landed.
  private func drainHideCompletions() {
    let completions = pendingHideCompletions
    pendingHideCompletions = []
    completions.forEach { $0() }
  }

  /// The hide these were waiting on never landed — a show, or a system
  /// reset, took over. Running them now would fire a paste keystroke at
  /// whatever happens to be frontmost, so they are dropped instead; the
  /// clipboard monitor's own watchdog is what unpauses it.
  private func discardHideCompletions() {
    guard !pendingHideCompletions.isEmpty else { return }
    pendingHideCompletions = []
    AppLogger.lifecycle.debug(
      "Hide transition was superseded; dropped its pending completion."
    )
  }

  private func hideWithScaleAnimation(generation: Int) {
    guard let contentView = self.contentView, let layer = contentView.layer else {
      finishHiding(generation: generation)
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

    NSAnimationContext.runAnimationGroup(
      { context in
        context.duration = 0.2
        self.animator().alphaValue = 0.0
      },
      completionHandler: {
        guard self.transitionGeneration == generation else { return }
        layer.removeAllAnimations()
        layer.transform = CATransform3DIdentity
        self.finishHiding(generation: generation)
      })
  }

  private func hideWithSlideAnimation(generation: Int) {
    guard let contentView = self.contentView, let layer = contentView.layer else {
      finishHiding(generation: generation)
      return
    }

    let offset = slideOffset(for: activePosition, in: restingFrame ?? frame)
    let endTransform = CATransform3DMakeTranslation(offset.x, offset.y, 0)

    let slide = SlideTiming.animation(duration: SlideTiming.hide)
    slide.fromValue = NSValue(caTransform3D: CATransform3DIdentity)
    slide.toValue = NSValue(caTransform3D: endTransform)

    layer.add(slide, forKey: "slideOut")
    layer.transform = endTransform

    NSAnimationContext.runAnimationGroup(
      { context in
        context.duration = SlideTiming.hide
        context.timingFunction = CAMediaTimingFunction(name: .easeIn)
        self.animator().alphaValue = 0.0
      },
      completionHandler: {
        guard self.transitionGeneration == generation else { return }
        layer.removeAllAnimations()
        layer.transform = CATransform3DIdentity
        self.finishHiding(generation: generation)
      })
  }

  private func finishHiding(generation: Int) {
    guard transitionGeneration == generation else { return }

    self.orderOut(nil)
    presentationState = .hidden

    if let restingFrame {
      self.setFrame(restingFrame, display: false, animate: false)
    }

    // Reactivating the previous app pulls the user to whichever Space that
    // app lives on. That is the right thing when they never left, and a
    // teleport back to where they started when they did.
    if restoresPreviousAppAfterHiding,
      !activeSpaceDidChangeWhileShowing,
      let previousApp
    {
      previousApp.activate(options: [])
    }

    guard !pendingHideCompletions.isEmpty else { return }

    // Let the reactivated app settle before the paste keystroke lands.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
      self?.drainHideCompletions()
    }
  }

  func reconcilePresentationState() {
    if presentationState == .visible && !isVisible {
      resetAfterSystemEvent()
    }
  }

  func resetAfterSystemEvent() {
    discardHideCompletions()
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
    // `orderFrontRegardless()` has already placed the panel on the active
    // Space. Following it with `makeKeyAndOrderFront(_:)` orders the panel a
    // second time through the regular path, which for an inactive accessory
    // app can re-resolve the target Space to whichever one the app last held a
    // window on. `makeKey()` takes focus without ordering again.
    orderFrontRegardless()
    makeKey()
    recoverIfPanelMissedActiveSpace()
  }

  /// The failure this guards against is invisible from inside the app: the
  /// panel is ordered in and `isVisible` is true, it is just sitting on a Space
  /// the user is not looking at. `isOnActiveSpace` is the one public signal
  /// that distinguishes the two, so check it and try to undo it before the user
  /// ever sees the missing panel.
  private func recoverIfPanelMissedActiveSpace() {
    guard !isOnActiveSpace else { return }

    detachFromCurrentSpace()
    orderFrontRegardless()
    makeKey()

    guard !isOnActiveSpace else { return }

    // `.canJoinAllSpaces` is not being honored for this window any more. Ask
    // for the weaker guarantee instead of insisting on the one being ignored.
    orderOut(nil)
    collectionBehavior = Self.fallbackSpaceBehavior
    orderFrontRegardless()
    makeKey()
  }


  /// Ordering the panel out drops the window server's record of which Space it
  /// belongs to, so the next order-in has to resolve against the Space the user
  /// is actually on. Re-assigning `collectionBehavior` on a window that is
  /// already on screen does not do this: the value is unchanged from AppKit's
  /// point of view, so nothing is pushed down to the window server.
  private func detachFromCurrentSpace() {
    orderOut(nil)
    collectionBehavior = []
    collectionBehavior = Self.spaceBehavior
  }


  /// `.stationary` means "stays visible and stationary, like the desktop
  /// window" - it anchors the panel to the desktop it was ordered onto, which
  /// is the exact opposite of following the user between Spaces. It was
  /// outvoting `.canJoinAllSpaces`, so it is gone.
  private static let spaceBehavior: NSWindow.CollectionBehavior = [
    .canJoinAllSpaces, .fullScreenAuxiliary,
  ]

  /// Last resort. `.moveToActiveSpace` is a weaker promise than
  /// `.canJoinAllSpaces` - the panel lives on one Space and is dragged to the
  /// active one - but it is a promise the window server has to act on rather
  /// than a standing property it can drift out of sync with.
  private static let fallbackSpaceBehavior: NSWindow.CollectionBehavior = [
    .moveToActiveSpace, .fullScreenAuxiliary,
  ]

  private func applySpaceCollectionBehavior() {
    collectionBehavior = Self.spaceBehavior
  }

  /// `NSScreen.main` is the screen holding the key window, which for a menu bar
  /// app that owns no active window can point at a display the user left long
  /// ago. Prefer the screen under the cursor, and never fall through to nothing.
  private func screenForPresentation() -> NSScreen? {
    let mouseLocation = NSEvent.mouseLocation
    return NSScreen.screens.first { screen in
      screen.frame.contains(mouseLocation)
    } ?? NSScreen.main ?? NSScreen.screens.first
  }

  private func observeActiveSpaceChanges() {
    activeSpaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.activeSpaceDidChangeNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      guard let self else { return }
      // Matched as case patterns rather than compared with `==`: the
      // `Equatable` conformance is main actor-isolated and this closure is not.
      switch self.presentationState {
      case .showing, .visible:
        self.activeSpaceDidChangeWhileShowing = true
      case .hidden, .hiding:
        break
      }
    }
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

  /// Notification Center's timing is private - Apple has never published the
  /// curve - so this matches it through Apple's own spring model instead:
  /// `perceptualDuration` and `bounce`, the same parameterisation behind
  /// SwiftUI's system springs. A bounce of zero is critically damped, which
  /// decelerates into place and stops rather than overshooting; Notification
  /// Center never visibly overshoots. Dismissal is quicker than presentation,
  /// which is the asymmetry most Apple panels use.
  ///
  /// Raise `bounce` towards 0.15 for a little life at the end of the travel.
  private enum SlideTiming {
    static let show: CFTimeInterval = 0.30
    static let hide: CFTimeInterval = 0.25
    static let bounce: CGFloat = 0

    static func animation(duration: CFTimeInterval) -> CASpringAnimation {
      let animation = CASpringAnimation(
        perceptualDuration: duration,
        bounce: bounce
      )
      animation.keyPath = "transform"
      animation.duration = animation.settlingDuration
      animation.fillMode = .forwards
      animation.isRemovedOnCompletion = false
      return animation
    }
  }

  /// How far the content sits outside the window's own bounds at the start of
  /// a slide in, or the end of a slide out.
  ///
  /// The panel used to travel by moving the window past the edge of the target
  /// screen. With a second display attached, that destination is not empty
  /// space - it is the other screen - so the panel was visibly sliding across
  /// the seam between them. Translating the content inside a stationary window
  /// keeps every pixel of the animation on the screen being summoned to, since
  /// a window never renders outside its own frame.
  private func slideOffset(
    for position: HistoryWindowPosition,
    in frame: NSRect
  ) -> CGPoint {
    switch position {
    case .bottom:
      return CGPoint(x: 0, y: -frame.height)
    case .top:
      return CGPoint(x: 0, y: frame.height)
    case .left:
      return CGPoint(x: -frame.width, y: 0)
    case .right:
      return CGPoint(x: frame.width, y: 0)
    }
  }

  private func startEventMonitoring() {
    stopEventMonitoring()

    // Monitor for clicks outside the window
    clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [
      .leftMouseDown, .rightMouseDown,
    ]) { [weak self] event in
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

      if event.keyCode == 53 {  // Escape key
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
    if let activeSpaceObserver {
      NSWorkspace.shared.notificationCenter.removeObserver(activeSpaceObserver)
    }
  }
}
