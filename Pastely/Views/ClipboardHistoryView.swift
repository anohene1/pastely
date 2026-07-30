//
//  ClipboardHistoryView.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import SwiftUI
import SwiftData

struct ClipboardHistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ClipboardItem.timestamp, order: .reverse) private var allItems: [ClipboardItem]

    @AppStorage("rememberHistorySearch") private var rememberHistorySearch = false
    @AppStorage("rememberHistoryScrollPosition") private var rememberHistoryScrollPosition = false
    @AppStorage("historyWindowPosition") private var historyWindowPosition = HistoryWindowPosition.bottom.rawValue
    @AppStorage("historyWindowStyle") private var historyWindowStyle = HistoryWindowStyle.floating.rawValue
    @State private var searchText = ""
    @State private var selectedIndex: Int = 0
    @State private var historySessionID = UUID()

    let onDismiss: () -> Void

    private var usesVerticalLayout: Bool {
        HistoryWindowPosition(rawValue: historyWindowPosition)?.isVertical ?? false
    }

    private var usesEdgePanelStyle: Bool {
        HistoryWindowStyle(rawValue: historyWindowStyle) == .edgePanel
    }

    private var windowPosition: HistoryWindowPosition {
        HistoryWindowPosition(rawValue: historyWindowPosition) ?? .bottom
    }

    private var contentAlignment: Alignment {
        switch windowPosition {
        case .bottom:
            return .bottom
        case .top:
            return .top
        case .left:
            return .leading
        case .right:
            return .trailing
        }
    }

    private var contentPadding: CGFloat {
        usesEdgePanelStyle ? 12 : 20
    }

    private var blurFieldOffset: CGSize {
        let distance: CGFloat = 18

        switch windowPosition {
        case .left:
            return CGSize(width: -distance, height: 0)
        case .right:
            return CGSize(width: distance, height: 0)
        case .top:
            return CGSize(width: 0, height: -distance)
        case .bottom:
            return CGSize(width: 0, height: distance)
        }
    }

    private var cardSpacing: CGFloat {
        usesEdgePanelStyle ? 12 : 20
    }

    private var filteredItems: [ClipboardItem] {
        if searchText.isEmpty {
            return allItems
        }

        return allItems.filter { item in
            // Search in text content
            if let text = item.textContent, text.localizedCaseInsensitiveContains(searchText) {
                return true
            }

            // Search in file names
            if let fileURLs = item.fileURLs {
                for path in fileURLs {
                    if path.localizedCaseInsensitiveContains(searchText) {
                        return true
                    }
                }
            }

            // Search in URL
            if let urlString = item.urlString, urlString.localizedCaseInsensitiveContains(searchText) {
                return true
            }

            // Search in source app
            if item.sourceApplication.localizedCaseInsensitiveContains(searchText) {
                return true
            }

            return false
        }
    }

    var body: some View {
        ZStack(alignment: contentAlignment) {
            if usesEdgePanelStyle {
                ZStack {
                    CardsListBackdrop(position: windowPosition)
                    EdgeBlurTint(position: windowPosition)
                }
                .padding(10)
                .offset(
                    x: blurFieldOffset.width,
                    y: blurFieldOffset.height
                )
            }

            // Main Content
            VStack(spacing: 0) {
                // Header Area
                Group {
                    if usesVerticalLayout {
                        HStack(spacing: 12) {
                            searchField
                                .frame(maxWidth: .infinity)
                            windowControls
                        }
                    } else {
                        ZStack {
                            searchField
                                .frame(width: 300)

                            HStack {
                                Spacer()
                                windowControls
                            }
                        }
                    }
                }
                .padding(.horizontal, contentPadding)
                .padding(.top, contentPadding)
                
                // Content Area
                if filteredItems.isEmpty {
                    emptyStateView
                } else {
                    ZStack {
                        ScrollViewReader { proxy in
                            Group {
                                if usesVerticalLayout {
                                    ScrollView(.vertical, showsIndicators: false) {
                                        LazyVStack(spacing: cardSpacing) {
                                            ForEach(Array(filteredItems.enumerated()), id: \.element.id) { index, item in
                                                clipboardCard(for: item, at: index)
                                            }
                                        }
                                        .padding(.horizontal, contentPadding)
                                    }
                                    .contentMargins(.vertical, contentPadding, for: .scrollContent)
                                } else {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        LazyHStack(spacing: cardSpacing) {
                                            ForEach(Array(filteredItems.enumerated()), id: \.element.id) { index, item in
                                                clipboardCard(for: item, at: index)
                                            }
                                        }
                                        .padding(.vertical, contentPadding)
                                    }
                                    .contentMargins(.horizontal, contentPadding, for: .scrollContent)
                                }
                            }
                            .onChange(of: selectedIndex) { _, newIndex in
                                // Scroll to the selected item by its ID
                                if newIndex >= 0 && newIndex < filteredItems.count {
                                    withAnimation(.easeOut(duration: 0.2)) {
                                        proxy.scrollTo(filteredItems[newIndex].id, anchor: .center)
                                    }
                                }
                            }
                        }
                        .id(historySessionID)
                    }
                }
            }
            .frame(
                width: usesEdgePanelStyle && usesVerticalLayout ? 340 : nil,
                height: usesEdgePanelStyle && !usesVerticalLayout ? 310 : nil
            )
        }
        .modifier(HistoryWindowSurfaceModifier(isNotificationCenterStyle: usesEdgePanelStyle))
        .ignoresSafeArea()
        .background(
            KeyboardNavigationView(
                selectedIndex: $selectedIndex,
                itemCount: filteredItems.count,
                searchText: $searchText,
                onEnter: { pasteSelectedItem() },
                onEscape: { onDismiss() }
            )
        )
        .onReceive(NotificationCenter.default.publisher(for: .clipboardHistoryWindowDidShow)) { _ in
            if !rememberHistorySearch {
                searchText = ""
            }

            if !rememberHistoryScrollPosition {
                selectedIndex = 0
                historySessionID = UUID()
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField("Search clipboard...", text: $searchText)
                .textFieldStyle(.plain)
                .font(.body)

            if !searchText.isEmpty {
                Button(action: { searchText = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(.white.opacity(0.15))
        )
    }

    private var windowControls: some View {
        HStack(spacing: 16) {
            SettingsLink {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(8)
                    .background(Circle().fill(.white.opacity(0.1)))
            }
            .buttonStyle(.plain)

            Button(action: {
                ClipboardHistoryWindowManager.shared.hideWindow()
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(8)
                    .background(Circle().fill(.white.opacity(0.1)))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])
        }
    }

    private func clipboardCard(for item: ClipboardItem, at index: Int) -> some View {
        ClipboardItemCard(
            item: item,
            isSelected: selectedIndex == index,
            onTap: {
                pasteFromClipboard(item)
            },
            onDelete: {
                deleteItem(item)
            },
            cardWidth: usesVerticalLayout ? 300 : 240
        )
        .id(item.id)
        .transition(.scale.combined(with: .opacity))
    }
    
    // MARK: - Actions
    
    private func pasteSelectedItem() {
        guard selectedIndex >= 0 && selectedIndex < filteredItems.count else { return }
        let item = filteredItems[selectedIndex]
        pasteFromClipboard(item)
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 48))
                .foregroundStyle(.secondary.opacity(0.3))
            
            Text(searchText.isEmpty ? "Clipboard is empty" : "No matches found")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func pasteFromClipboard(_ item: ClipboardItem) {
        // Pause clipboard monitoring to prevent capturing this internal copy
        ClipboardMonitor.shared?.pauseMonitoring()
        
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        var success = false

        // Copy based on content type
        switch item.contentType {
        case .text, .rtf, .html:
            if let text = item.textContent {
                pasteboard.setString(text, forType: .string)
                success = true
            }
            if let rtfData = item.rtfData {
                pasteboard.setData(rtfData, forType: .rtf)
            }
            if let htmlContent = item.htmlContent {
                pasteboard.setString(htmlContent, forType: .html)
            }

        case .image:
            if let imageData = item.imageData, let image = NSImage(data: imageData) {
                pasteboard.writeObjects([image])
                success = true
            }

        case .fileURL:
            if let fileURLs = item.fileURLs {
                let urls = fileURLs.compactMap { URL(fileURLWithPath: $0) }
                pasteboard.writeObjects(urls as [NSPasteboardWriting])
                success = true
            }

        case .url:
            if let urlString = item.urlString {
                pasteboard.setString(urlString, forType: .URL)
                pasteboard.setString(urlString, forType: .string)
                success = true
            }

        case .color:
            if let colorData = item.colorData {
                pasteboard.setData(colorData, forType: .color)
                success = true
            }

        case .pdf:
            if let pdfData = item.pdfData {
                pasteboard.setData(pdfData, forType: .pdf)
                success = true
            }

        default:
            break
        }

        if success {
            // Small delay to ensure animation can run smoothly
            DispatchQueue.main.async {
                // Hide the window and paste after focus is restored
                ClipboardHistoryWindowManager.shared.hideWindowAndPaste {
                    // Update timestamp now that window is hidden
                    self.moveItemToFront(item)
                    self.simulatePaste()
                }
            }
        } else {
            // Resume monitoring if paste failed
            ClipboardMonitor.shared?.resumeMonitoring()
        }
    }
    
    private func moveItemToFront(_ item: ClipboardItem) {
        item.timestamp = Date()
        do {
            try modelContext.save()
        } catch {
            // Failed to save timestamp update
        }
    }
    
    /// Simulates a Cmd+V keystroke to paste clipboard content
    private func simulatePaste() {
        // Create key down event for 'V' with Command modifier
        let source = CGEventSource(stateID: .hidSystemState)
        
        // 'V' key has keycode 9
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true)
        keyDown?.flags = .maskCommand
        
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
        keyUp?.flags = .maskCommand
        
        // Post the events to paste
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
        
        // Resume monitoring after paste is complete
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            ClipboardMonitor.shared?.resumeMonitoring()
        }
    }

    private func deleteItem(_ item: ClipboardItem) {
        withAnimation {
            modelContext.delete(item)
            try? modelContext.save()
        }
    }
}

// Helper for Visual Effect Background
struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    
    func makeNSView(context: Context) -> NSVisualEffectView {
        let visualEffectView = NSVisualEffectView()
        visualEffectView.material = material
        visualEffectView.blendingMode = blendingMode
        visualEffectView.state = .active
        return visualEffectView
    }
    
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

/// A single tint-free backdrop blur behind the complete cards list.
/// Unlike NSVisualEffectView, this adds no semantic material color.
private struct CardsListBackdrop: NSViewRepresentable {
    let position: HistoryWindowPosition

    func makeNSView(context: Context) -> TintFreeBackdropView {
        TintFreeBackdropView(
            blurRadius: 2,
            position: position
        )
    }

    func updateNSView(_ nsView: TintFreeBackdropView, context: Context) {
        nsView.blurRadius = 2
        nsView.position = position
    }
}

private struct EdgeBlurTint: View {
    let position: HistoryWindowPosition

    private var gradient: LinearGradient {
        switch position {
        case .left:
            return LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.07), location: 0),
                    .init(color: .black.opacity(0.07), location: 0.7),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        case .right:
            return LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black.opacity(0.07), location: 0.3),
                    .init(color: .black.opacity(0.07), location: 1)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        case .top:
            return LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.07), location: 0),
                    .init(color: .black.opacity(0.07), location: 0.7),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        case .bottom:
            return LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black.opacity(0.07), location: 0.3),
                    .init(color: .black.opacity(0.07), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    var body: some View {
        Rectangle()
            .fill(gradient)
            .mask(
                Rectangle()
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0),
                                .init(color: .white, location: 0.025),
                                .init(color: .white, location: 0.975),
                                .init(color: .clear, location: 1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0),
                                .init(color: .white, location: 0.05),
                                .init(color: .white, location: 0.95),
                                .init(color: .clear, location: 1)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            )
            .allowsHitTesting(false)
    }
}

private final class TintFreeBackdropView: NSView {
    private let backdropLayer: CALayer?
    private var blurFilter: AnyObject?
    private var blurMaskSize = CGSize.zero

    var blurRadius: CGFloat {
        didSet {
            blurFilter?.setValue(blurRadius, forKey: "inputRadius")
            backdropLayer?.setNeedsDisplay()
        }
    }

    var position: HistoryWindowPosition {
        didSet {
            guard position != oldValue else { return }
            blurMaskSize = .zero
            needsLayout = true
        }
    }

    init(
        blurRadius: CGFloat,
        position: HistoryWindowPosition
    ) {
        self.blurRadius = blurRadius
        self.position = position

        if let backdropType = NSClassFromString("CABackdropLayer") as? CALayer.Type {
            backdropLayer = backdropType.init()
        } else {
            backdropLayer = nil
        }

        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.isOpaque = false
        layer?.masksToBounds = true

        guard let backdropLayer else { return }

        backdropLayer.backgroundColor = NSColor.clear.cgColor
        backdropLayer.isOpaque = false
        backdropLayer.masksToBounds = true
        backdropLayer.setValue(1, forKey: "scale")
        backdropLayer.setValue(true, forKey: "allowsGroupOpacity")
        backdropLayer.setValue(true, forKey: "enabled")
        backdropLayer.setValue(true, forKey: "windowServerAware")
        backdropLayer.setValue(false, forKey: "disablesOccludedBackdropBlurs")

        let filterClass: AnyObject? = NSClassFromString("CAFilter")
        let selector = NSSelectorFromString("filterWithType:")

        if let filterClass,
           filterClass.responds(to: selector),
           let filter = filterClass.perform(
               selector,
               with: "variableBlur"
           )?.takeUnretainedValue() as AnyObject? {
            filter.setValue(blurRadius, forKey: "inputRadius")
            filter.setValue(true, forKey: "inputNormalizeEdges")
            blurFilter = filter
            backdropLayer.filters = [filter]
        }

        layer?.addSublayer(backdropLayer)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backdropLayer?.frame = bounds
        CATransaction.commit()

        updateBlurMaskIfNeeded()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        backdropLayer?.setValue(window != nil, forKey: "enabled")
        backdropLayer?.setValue(true, forKey: "windowServerAware")
        backdropLayer?.setValue(false, forKey: "disablesOccludedBackdropBlurs")
    }

    /// White keeps the requested blur strength through 60% of the radius.
    /// The grayscale ramp then reduces the blur itself to zero at the edge,
    /// avoiding any layer mask that would disable backdrop capture.
    private func updateBlurMaskIfNeeded() {
        let size = bounds.size
        guard size.width > 0, size.height > 0, size != blurMaskSize else {
            return
        }

        blurMaskSize = size

        guard let mask = Self.directionalBlurMask(
            for: size,
            position: position
        ) else { return }
        blurFilter?.setValue(mask, forKey: "inputMaskImage")
        backdropLayer?.filters = blurFilter.map { [$0] }
        backdropLayer?.setNeedsDisplay()
    }

    private static func directionalBlurMask(
        for size: CGSize,
        position: HistoryWindowPosition
    ) -> CGImage? {
        let width = max(1, Int(ceil(size.width)))
        let height = max(1, Int(ceil(size.height)))
        let edgeFeather: CGFloat = 24
        var pixels = [UInt8](
            repeating: 0,
            count: width * height * 4
        )

        func smoothstep(_ value: CGFloat) -> CGFloat {
            let t = min(1, max(0, value))
            return t * t * (3 - (2 * t))
        }

        for y in 0..<height {
            for x in 0..<width {
                let px = CGFloat(x) + 0.5
                let py = CGFloat(y) + 0.5
                let w = CGFloat(width)
                let h = CGFloat(height)

                let directionalStrength: CGFloat
                switch position {
                case .left:
                    directionalStrength = smoothstep(
                        (w - px) / (w * 0.3)
                    )
                case .right:
                    directionalStrength = smoothstep(
                        px / (w * 0.3)
                    )
                case .top:
                    directionalStrength = smoothstep(
                        py / (h * 0.28)
                    )
                case .bottom:
                    directionalStrength = smoothstep(
                        (h - py) / (h * 0.28)
                    )
                }

                let horizontalEdge = min(
                    smoothstep(px / edgeFeather),
                    smoothstep((w - px) / edgeFeather)
                )
                let verticalEdge = min(
                    smoothstep(py / edgeFeather),
                    smoothstep((h - py) / edgeFeather)
                )
                let strength = directionalStrength
                    * horizontalEdge
                    * verticalEdge
                let alpha = UInt8(
                    min(255, max(0, Int((strength * 255).rounded())))
                )
                let offset = ((y * width) + x) * 4

                // Premultiplied white; the filter reads the alpha ramp.
                pixels[offset] = alpha
                pixels[offset + 1] = alpha
                pixels[offset + 2] = alpha
                pixels[offset + 3] = alpha
            }
        }

        guard let provider = CGDataProvider(
            data: Data(pixels) as CFData
        ) else {
            return nil
        }

        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(
                rawValue: CGImageAlphaInfo.premultipliedLast.rawValue
            ),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }
}

// MARK: - Keyboard Navigation Handler
struct KeyboardNavigationView: NSViewRepresentable {
    @Binding var selectedIndex: Int
    let itemCount: Int
    @Binding var searchText: String
    let onEnter: () -> Void
    let onEscape: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    func makeNSView(context: Context) -> KeyboardHandlingView {
        let view = KeyboardHandlingView()
        view.coordinator = context.coordinator
        
        // Listen for window show notification to regain first responder
        NotificationCenter.default.addObserver(
            forName: .clipboardHistoryWindowDidShow,
            object: nil,
            queue: .main
        ) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                view.window?.makeFirstResponder(view)
            }
        }
        
        return view
    }
    
    func updateNSView(_ nsView: KeyboardHandlingView, context: Context) {
        context.coordinator.parent = self
        // Don't force first responder on every update - this steals focus from the search field
        // The view will become first responder automatically when needed via viewDidMoveToWindow
    }
    
    class Coordinator {
        var parent: KeyboardNavigationView

        init(_ parent: KeyboardNavigationView) {
            self.parent = parent
        }

        func navigateLeft() {
            if parent.selectedIndex > 0 {
                parent.selectedIndex -= 1
            }
        }

        func navigateRight() {
            if parent.selectedIndex < parent.itemCount - 1 {
                parent.selectedIndex += 1
            }
        }

        func handleEnter() {
            parent.onEnter()
        }

        func handleEscape() {
            parent.onEscape()
        }

        func handleCharacter(_ character: String) {
            // Append character to search text - this will trigger SwiftUI to update
            parent.searchText += character
        }

        func handleBackspace() {
            if !parent.searchText.isEmpty {
                parent.searchText.removeLast()
            }
        }
    }
}

class KeyboardHandlingView: NSView {
    weak var coordinator: KeyboardNavigationView.Coordinator?
    
    override var acceptsFirstResponder: Bool { true }
    
    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 123, 126: // Left or up arrow
            coordinator?.navigateLeft()
        case 124, 125: // Right or down arrow
            coordinator?.navigateRight()
        case 36: // Return/Enter
            coordinator?.handleEnter()
        case 53: // Escape
            coordinator?.handleEscape()
        case 51: // Delete/Backspace
            coordinator?.handleBackspace()
            focusTextField()
        default:
            // Check if this is a regular printable character
            if let characters = event.characters, !characters.isEmpty {
                // Filter out modifier keys and non-printable characters
                let modifierFlags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                let hasCommandOrControl = modifierFlags.contains(.command) || modifierFlags.contains(.control)

                // If it's a regular character without command/control, forward to search
                if !hasCommandOrControl {
                    coordinator?.handleCharacter(characters)
                    focusTextField()
                } else {
                    super.keyDown(with: event)
                }
            } else {
                super.keyDown(with: event)
            }
        }
    }

    private func focusTextField() {
        // Find the NSTextField in the view hierarchy and make it first responder
        if let window = self.window {
            findTextField(in: window.contentView)?.becomeFirstResponder()
        }
    }

    private func findTextField(in view: NSView?) -> NSTextField? {
        guard let view = view else { return nil }

        if let textField = view as? NSTextField {
            return textField
        }

        for subview in view.subviews {
            if let found = findTextField(in: subview) {
                return found
            }
        }

        return nil
    }
    
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // Become first responder when added to window
        DispatchQueue.main.async {
            self.window?.makeFirstResponder(self)
        }
    }
}

private struct HistoryWindowSurfaceModifier: ViewModifier {
    let isNotificationCenterStyle: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isNotificationCenterStyle {
            content
                .background(Color.clear)
        } else {
            content
                .compatibilityGlassEffect(cornerRadius: 24)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }
}

// MARK: - Backward Compatibility Extension
extension View {
    @ViewBuilder
    func compatibilityGlassEffect(cornerRadius: CGFloat) -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffect(in: .rect(cornerRadius: cornerRadius))
        } else {
            self.background(
                VisualEffectView(material: .hudWindow, blendingMode: .behindWindow)
            )
        }
    }
}
