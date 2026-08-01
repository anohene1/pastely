//
//  ClipboardHistoryView.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import AppKit
import SwiftData
import SwiftUI

struct ClipboardHistoryView: View {
  @Environment(\.modelContext) private var modelContext
  @Environment(\.openWindow) private var openWindow
  @Query(sort: \ClipboardItem.timestamp, order: .reverse) private var allItems: [ClipboardItem]

  @AppStorage(AppPreferenceKey.rememberHistorySearch)
  private var rememberHistorySearch = false
  @AppStorage(AppPreferenceKey.rememberHistoryScrollPosition)
  private var rememberHistoryScrollPosition = false
  @AppStorage(AppPreferenceKey.historyWindowPosition)
  private var historyWindowPosition = HistoryWindowPosition.bottom.rawValue
  @AppStorage(AppPreferenceKey.historyWindowStyle)
  private var historyWindowStyle = HistoryWindowStyle.floating.rawValue
  @State private var searchText = ""
  @State private var selectedIndex: Int = 0
  @State private var historySessionID = UUID()

  let onDismiss: () -> Void
  private let pasteService: ClipboardPasteService

  @MainActor
  init(onDismiss: @escaping () -> Void) {
    self.init(
      onDismiss: onDismiss,
      pasteService: ClipboardPasteService()
    )
  }

  @MainActor
  init(
    onDismiss: @escaping () -> Void,
    pasteService: ClipboardPasteService
  ) {
    self.onDismiss = onDismiss
    self.pasteService = pasteService
  }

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
    switch windowPosition {
    case .left:
      return CGSize(width: -18, height: 0)
    case .right:
      return CGSize(width: 18, height: 0)
    case .top:
      return CGSize(width: 0, height: -48)
    case .bottom:
      return CGSize(width: 0, height: 48)
    }
  }

  private var blurFieldHeight: CGFloat? {
    usesVerticalLayout ? nil : 350
  }

  private var horizontalContentOffset: CGFloat {
    guard usesEdgePanelStyle else { return 0 }

    switch windowPosition {
    case .top:
      return -30
    case .bottom:
      return 30
    case .left, .right:
      return 0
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
            .id(windowPosition)
          EdgeBlurTint(position: windowPosition)
        }
        .frame(height: blurFieldHeight)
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
      .offset(y: horizontalContentOffset)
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

  /// Backdrop for the header controls. The blur field only reaches the
  /// cards, so in ambient mode each control carries its own
  /// behind-window blur and a stronger wash — otherwise they float
  /// over the bare desktop and vanish on busy or light screens.
  @ViewBuilder
  private func controlBackdrop(
    in shape: some Shape,
    opacity: Double
  ) -> some View {
    if usesEdgePanelStyle {
      ZStack {
        VisualEffectView(
          material: .hudWindow,
          blendingMode: .behindWindow
        )
        .clipShape(shape)

        shape.fill(.white.opacity(opacity + 0.07))
      }
    } else {
      shape.fill(.white.opacity(opacity))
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
      controlBackdrop(
        in: RoundedRectangle(cornerRadius: 10),
        opacity: 0.15
      )
    )
  }

  private var windowControls: some View {
    HStack(spacing: 16) {
      Button {
        NSApp.activate(ignoringOtherApps: true)
        openWindow(id: PastelyApp.settingsWindowID)
      } label: {
        Image(systemName: "gearshape.fill")
          .font(.system(size: 14, weight: .bold))
          .foregroundStyle(.white.opacity(0.8))
          .padding(8)
          .background(controlBackdrop(in: Circle(), opacity: 0.1))
      }
      .buttonStyle(.plain)

      Button(action: {
        ClipboardHistoryWindowManager.shared.hideWindow()
      }) {
        Image(systemName: "xmark")
          .font(.system(size: 14, weight: .bold))
          .foregroundStyle(.white.opacity(0.8))
          .padding(8)
          .background(controlBackdrop(in: Circle(), opacity: 0.1))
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
    pasteService.paste(
      item: item,
      modelContext: modelContext,
      using: .shared
    )
  }

  private func deleteItem(_ item: ClipboardItem) {
    withAnimation {
      modelContext.delete(item)
      try? modelContext.save()
    }
  }
}
