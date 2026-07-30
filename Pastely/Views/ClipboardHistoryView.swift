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
    @State private var searchText = ""
    @State private var selectedIndex: Int = 0
    @State private var historySessionID = UUID()

    let onDismiss: () -> Void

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
        ZStack {
            // Main Content
            VStack(spacing: 0) {
                // Header Area
                HStack(spacing: 16) {
                
                    
                    Spacer()
                    
                    // Search Bar - Slightly more solid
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
                    .frame(width: 300)
                    
                    Spacer()

                    // Settings Button
                    SettingsLink {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.8))
                            .padding(8)
                            .background(Circle().fill(.white.opacity(0.1)))
                    }
                    .buttonStyle(.plain)

                    // Close Button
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
                .padding(.horizontal, 20)
                .padding(.top, 20)
                
                // Content Area
                if filteredItems.isEmpty {
                    emptyStateView
                } else {
                    ScrollViewReader { proxy in
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(spacing: 20) {
                                ForEach(Array(filteredItems.enumerated()), id: \.element.id) { index, item in
                                    ClipboardItemCard(
                                        item: item,
                                        isSelected: selectedIndex == index,
                                        onTap: {
                                            // Don't animate selection - just paste directly
                                            pasteFromClipboard(item)
                                        },
                                        onDelete: {
                                            deleteItem(item)
                                        }
                                    )
                                    .id(item.id) // Use item ID, not index
                                    .transition(.scale.combined(with: .opacity))
                                }
                            }
                            .padding(.vertical, 20)
                        }
                        .contentMargins(.horizontal, 20, for: .scrollContent)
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
        .compatibilityGlassEffect(cornerRadius: 24)
        .clipShape(RoundedRectangle(cornerRadius: 24))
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
        case 123: // Left arrow
            coordinator?.navigateLeft()
        case 124: // Right arrow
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
