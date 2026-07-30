//
//  SettingsView.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import SwiftUI
import SwiftData
import ServiceManagement
import AppKit
import OSLog

struct SettingsView: View {
    private enum SettingsDestination: String, CaseIterable, Identifiable {
        case general
        case history
        case appearance
        case about

        var id: Self { self }

        var title: String {
            switch self {
            case .general: "General"
            case .history: "History"
            case .appearance: "Appearance"
            case .about: "About"
            }
        }

        var systemImage: String {
            switch self {
            case .general: "gearshape"
            case .history: "clock.arrow.circlepath"
            case .appearance: "paintbrush"
            case .about: "info.circle"
            }
        }

        var color: Color {
            switch self {
            case .general: .gray
            case .history: .blue
            case .appearance: .orange
            case .about: .purple
            }
        }

    }

    @Environment(\.modelContext) private var modelContext
    @Query private var allItems: [ClipboardItem]
    @State private var selectedDestination: SettingsDestination = .appearance

    @AppStorage(AppPreferenceKey.maxHistoryItems)
    private var maxHistoryItems: Int = 500
    @AppStorage(AppPreferenceKey.autoDeleteDays)
    private var autoDeleteDays: Int = 0
    @AppStorage(AppPreferenceKey.launchAtLogin)
    private var launchAtLogin = false
    @AppStorage(AppPreferenceKey.rememberHistorySearch)
    private var rememberHistorySearch = false
    @AppStorage(AppPreferenceKey.rememberHistoryScrollPosition)
    private var rememberHistoryScrollPosition = false
    @AppStorage(AppPreferenceKey.historyWindowPosition)
    private var historyWindowPosition = HistoryWindowPosition.bottom.rawValue
    @AppStorage(AppPreferenceKey.historyWindowAnimation)
    private var historyWindowAnimation = HistoryWindowAnimation.scale.rawValue
    @AppStorage(AppPreferenceKey.historyWindowStyle)
    private var historyWindowStyle = HistoryWindowStyle.floating.rawValue

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedDestination) {
                ForEach(SettingsDestination.allCases) { destination in
                    Label {
                        Text(destination.title)
                    } icon: {
                        Image(systemName: destination.systemImage)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(
                                destination.color.gradient,
                                in: RoundedRectangle(cornerRadius: 5, style: .continuous)
                            )
                    }
                        .tag(destination)
                }
            }
            .navigationTitle("Pastely")
            .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 220)
        } detail: {
            selectedSettingsPage
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar(removing: .sidebarToggle)
        .background(SettingsWindowConfigurator())
        .frame(width: 860, height: 640)
        .onAppear {
            dismissHistoryWindow()
        }
        .onChange(of: historyWindowStyle) { _, _ in
            dismissHistoryWindow()
        }
        .onChange(of: historyWindowPosition) { _, _ in
            dismissHistoryWindow()
        }
    }

    @ViewBuilder
    private var selectedSettingsPage: some View {
        switch selectedDestination {
        case .general:
            generalSettings
        case .history:
            historySettings
        case .appearance:
            appearanceSettings
        case .about:
            aboutSettings
        }
    }

    private var generalSettings: some View {
        Form {
            Section {
                Toggle("Launch Pastely at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        setLaunchAtLogin(enabled: newValue)
                    }
            } header: {
                Text("Startup")
            } footer: {
                Text("Pastely starts quietly in the menu bar.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("General")
        .onAppear {
            checkLaunchAtLoginStatus()
        }
    }

    private var historySettings: some View {
        Form {
            Section("History Limits") {
                SettingsSliderRow(
                    title: "Maximum items",
                    value: "\(maxHistoryItems)",
                    range: 50...10000,
                    step: 50,
                    selection: Binding(
                        get: { Double(maxHistoryItems) },
                        set: { maxHistoryItems = Int($0) }
                    )
                )

                SettingsSliderRow(
                    title: "Auto-delete",
                    value: autoDeleteDays == 0 ? "Never" : "\(autoDeleteDays) days",
                    range: 0...365,
                    step: 1,
                    selection: Binding(
                        get: { Double(autoDeleteDays) },
                        set: { autoDeleteDays = Int($0) }
                    )
                )
            }

            Section {
                Toggle("Remember search query", isOn: $rememberHistorySearch)
                Toggle("Remember scroll position", isOn: $rememberHistoryScrollPosition)
            } header: {
                Text("Restore State")
            } footer: {
                Text("Disabled options reset each time the history panel opens.")
            }

            Section("Storage") {
                LabeledContent("Items", value: "\(allItems.count)")
                LabeledContent("Storage used", value: calculateStorageSize())

                Button(role: .destructive) {
                    clearAllHistory()
                } label: {
                    Label("Clear All History", systemImage: "trash")
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("History")
    }

    private var appearanceSettings: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    ForEach(HistoryWindowStyle.allCases) { style in
                        VisualOptionButton(
                            title: style.displayName,
                            isSelected: historyWindowStyle == style.rawValue
                        ) {
                            historyWindowStyle = style.rawValue
                        } preview: {
                            HistoryPanelIllustration(
                                style: style,
                                position: selectedWindowPosition
                            )
                        }
                    }
                }
            } header: {
                Text("Style")
            } footer: {
                Text("Glass uses a contained material. Ambient blends the panel into the desktop.")
            }

            Section("Position") {
                HStack(spacing: 12) {
                    ForEach(HistoryWindowPosition.allCases) { position in
                        VisualOptionButton(
                            title: position.displayName,
                            isSelected: historyWindowPosition == position.rawValue
                        ) {
                            historyWindowPosition = position.rawValue
                        } preview: {
                            HistoryPanelIllustration(
                                style: selectedWindowStyle,
                                position: position
                            )
                        }
                    }
                }
            }

            Section("Motion") {
                Picker("Open and close with", selection: $historyWindowAnimation) {
                    ForEach(HistoryWindowAnimation.allCases) { animation in
                        Text(animation.displayName).tag(animation.rawValue)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Appearance")
    }

    private var aboutSettings: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    Image("PastelySettingsIcon")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 58, height: 58)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Pastely")
                            .font(.title3.bold())
                        Text("Version \(appVersion)")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Status") {
                HStack {
                    Label("Clipboard monitoring", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.primary, .green)
                    Spacer()
                    Text("Active")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("About")
    }

    private var selectedWindowStyle: HistoryWindowStyle {
        HistoryWindowStyle(rawValue: historyWindowStyle) ?? .floating
    }

    private var appVersion: String {
        Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "—"
    }

    private var selectedWindowPosition: HistoryWindowPosition {
        HistoryWindowPosition(rawValue: historyWindowPosition) ?? .bottom
    }

    private func dismissHistoryWindow() {
        ClipboardHistoryWindowManager.shared.hideWindow(restorePreviousApp: false)
    }

    private func calculateStorageSize() -> String {
        var totalSize: Int64 = 0

        for item in allItems {
            if let imageData = item.imageData {
                totalSize += Int64(imageData.count)
            }
            if let rtfData = item.rtfData {
                totalSize += Int64(rtfData.count)
            }
            if let colorData = item.colorData {
                totalSize += Int64(colorData.count)
            }
            if let pdfData = item.pdfData {
                totalSize += Int64(pdfData.count)
            }
            if let text = item.textContent {
                totalSize += Int64(text.utf8.count)
            }
            if let html = item.htmlContent {
                totalSize += Int64(html.utf8.count)
            }
        }

        return ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
    }

    private func clearAllHistory() {
        withAnimation {
            for item in allItems {
                modelContext.delete(item)
            }
            try? modelContext.save()
        }
    }
    
    // Check actual system status to keep UI in sync
    private func checkLaunchAtLoginStatus() {
        if #available(macOS 13.0, *) {
            let status = SMAppService.mainApp.status
            if status == .enabled {
                launchAtLogin = true
            } else {
                launchAtLogin = false
            }
        }
    }

    private func setLaunchAtLogin(enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    if SMAppService.mainApp.status == .enabled {
                        return
                    }
                    try SMAppService.mainApp.register()
                } else {
                    if SMAppService.mainApp.status == .notRegistered {
                        return
                    }
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                AppLogger.lifecycle.error(
                    "Failed to update launch at login: \(error)"
                )
                // Revert toggle if failed
                DispatchQueue.main.async {
                    self.launchAtLogin = !enabled
                }
            }
        }
    }
}

private struct SettingsWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> SettingsWindowConfigurationView {
        SettingsWindowConfigurationView()
    }

    func updateNSView(
        _ nsView: SettingsWindowConfigurationView,
        context: Context
    ) {
        nsView.configureWindow()
    }
}

private final class SettingsWindowConfigurationView: NSView {
    private var windowUpdateObserver: NSObjectProtocol?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()

        if let windowUpdateObserver {
            NotificationCenter.default.removeObserver(windowUpdateObserver)
        }

        windowUpdateObserver = window.map { window in
            NotificationCenter.default.addObserver(
                forName: NSWindow.didUpdateNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                self?.removeSidebarToolbarItems()
            }
        }

        DispatchQueue.main.async { [weak self] in
            self?.configureWindow()
        }

        // SwiftUI can finish constructing the toolbar after the view attaches.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.removeSidebarToolbarItems()
        }
    }

    deinit {
        if let windowUpdateObserver {
            NotificationCenter.default.removeObserver(windowUpdateObserver)
        }
    }

    func configureWindow() {
        guard let window else { return }

        removeSidebarToolbarItems()
        window.level = .normal
        window.hidesOnDeactivate = false

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    fileprivate func removeSidebarToolbarItems() {
        guard let toolbar = window?.toolbar else { return }

        for index in toolbar.items.indices.reversed() {
            let item = toolbar.items[index]
            let searchableText = [
                item.itemIdentifier.rawValue,
                item.label,
                item.paletteLabel,
                item.toolTip ?? "",
                item.action.map(NSStringFromSelector) ?? ""
            ]
                .joined(separator: " ")
                .lowercased()

            if searchableText.contains("sidebar"),
               !searchableText.contains("trackingseparator") {
                toolbar.removeItem(at: index)
            }
        }
    }
}

private struct SettingsSliderRow: View {
    let title: String
    let value: String
    let range: ClosedRange<Double>
    let step: Double
    @Binding var selection: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(title)
                Spacer()
                Text(value)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Slider(value: $selection, in: range, step: step)
        }
    }
}

private struct VisualOptionButton<Preview: View>: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    @ViewBuilder let preview: Preview

    init(
        title: String,
        isSelected: Bool,
        action: @escaping () -> Void,
        @ViewBuilder preview: () -> Preview
    ) {
        self.title = title
        self.isSelected = isSelected
        self.action = action
        self.preview = preview()
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                ZStack {
                    preview
                        .padding(5)
                }
                .frame(height: 100)
                .background(
                    Color.primary.opacity(0.035),
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(
                            isSelected ? Color.accentColor : Color.primary.opacity(0.08),
                            lineWidth: isSelected ? 3 : 1
                        )
                }

                Text(title)
                    .font(.callout.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }
}

private struct HistoryPanelIllustration: View {
    let style: HistoryWindowStyle
    let position: HistoryWindowPosition

    private var panelAlignment: Alignment {
        switch position {
        case .top: .top
        case .bottom: .bottom
        case .left: .leading
        case .right: .trailing
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let isVertical = position.isVertical
            let panelWidth = isVertical ? size.width * 0.34 : size.width * 0.78
            let panelHeight = isVertical ? size.height * 0.83 : size.height * 0.42

            ZStack(alignment: panelAlignment) {
                MacDesktopIllustration()

                panel(isVertical: isVertical)
                    .frame(width: panelWidth, height: panelHeight)
                    .padding(5)
            }
            .clipShape(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(.white.opacity(0.16), lineWidth: 0.75)
            }
        }
    }

    @ViewBuilder
    private func panel(isVertical: Bool) -> some View {
        let content = panelContent(isVertical: isVertical)

        if style == .floating {
            content
                .padding(3)
                .background(
                    LinearGradient(
                        colors: [
                            .black.opacity(0.82),
                            Color(red: 0.11, green: 0.16, blue: 0.21).opacity(0.84)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 5, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .stroke(.white.opacity(0.22), lineWidth: 0.6)
                }
                .shadow(color: .black.opacity(0.38), radius: 4, y: 2)
        } else {
            content
                .padding(2)
                .background {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(.black.opacity(0.26))
                        .blur(radius: 5)
                        .padding(-5)
                }
        }
    }

    @ViewBuilder
    private func panelContent(isVertical: Bool) -> some View {
        if isVertical {
            VStack(spacing: 2) {
                panelToolbar

                ForEach(0..<2, id: \.self) { index in
                    historyCard(index: index, isVertical: true)
                }
            }
        } else {
            VStack(spacing: 2) {
                panelToolbar

                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { index in
                        historyCard(index: index, isVertical: false)
                    }
                }
            }
        }
    }

    private var panelToolbar: some View {
        HStack(spacing: 1.5) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(.white.opacity(0.2))
                .overlay(alignment: .leading) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 2.6, weight: .bold))
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(.leading, 2)
                }

            Image(systemName: "gearshape.fill")
                .font(.system(size: 3))
                .foregroundStyle(.white.opacity(0.72))
                .frame(width: 6)

            Image(systemName: "xmark")
                .font(.system(size: 3, weight: .bold))
                .foregroundStyle(.white.opacity(0.72))
                .frame(width: 5)
        }
        .frame(height: 7)
    }

    private func historyCard(index: Int, isVertical: Bool) -> some View {
        let colors: [Color] = [.orange, .blue, .pink]

        return ZStack(alignment: isVertical ? .top : .leading) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(.black.opacity(style == .floating ? 0.9 : 0.78))

            if isVertical {
                VStack(spacing: 0) {
                    HStack {
                        Circle()
                            .fill(.white.opacity(0.9))
                            .frame(width: 4, height: 4)
                            .overlay {
                                Circle()
                                    .fill(colors[index].opacity(0.75))
                                    .padding(1)
                            }

                        RoundedRectangle(cornerRadius: 1)
                            .fill(.white.opacity(0.82))
                            .frame(width: 12, height: 2)

                        Spacer()
                    }
                    .padding(.horizontal, 2)
                    .frame(height: 7)
                    .background(colors[index].opacity(0.88))

                    VStack(alignment: .leading, spacing: 2) {
                        RoundedRectangle(cornerRadius: 1)
                            .fill(.white.opacity(0.72))
                            .frame(width: 22, height: 2)
                        RoundedRectangle(cornerRadius: 1)
                            .fill(.white.opacity(0.34))
                            .frame(width: 16, height: 1.5)
                    }
                    .padding(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(colors[index].opacity(0.9))
                        .frame(width: 3)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 2) {
                            Circle()
                                .fill(colors[index])
                                .frame(width: 3, height: 3)
                            RoundedRectangle(cornerRadius: 1)
                                .fill(.white.opacity(0.8))
                                .frame(width: 10, height: 2)
                        }

                        RoundedRectangle(cornerRadius: 1)
                            .fill(.white.opacity(0.34))
                            .frame(width: 13, height: 1.5)
                    }
                    .padding(3)
                }
            }
        }
    }
}

private struct MacDesktopIllustration: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.12, green: 0.34, blue: 0.58),
                    Color(red: 0.19, green: 0.62, blue: 0.72),
                    Color(red: 0.08, green: 0.18, blue: 0.34)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Ellipse()
                .fill(.blue.opacity(0.4))
                .frame(width: 130, height: 55)
                .rotationEffect(.degrees(-25))
                .offset(x: 32, y: 18)
                .blur(radius: 5)

            VStack(spacing: 0) {
                HStack(spacing: 2) {
                    Circle().fill(.white.opacity(0.8)).frame(width: 2.5, height: 2.5)
                    RoundedRectangle(cornerRadius: 1)
                        .fill(.white.opacity(0.7))
                        .frame(width: 13, height: 1.5)
                    Spacer()
                    ForEach(0..<4, id: \.self) { _ in
                        Circle().fill(.white.opacity(0.78)).frame(width: 2, height: 2)
                    }
                }
                .padding(.horizontal, 4)
                .frame(height: 8)
                .background(.black.opacity(0.34))

                HStack {
                    VStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(.white.opacity(0.82))
                            .frame(width: 9, height: 8)
                        RoundedRectangle(cornerRadius: 1)
                            .fill(.white.opacity(0.55))
                            .frame(width: 11, height: 1.5)
                    }
                    Spacer()
                }
                .padding(7)

                Spacer()

                HStack(spacing: 3) {
                    ForEach([Color.blue, .orange, .green, .purple], id: \.self) { color in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(color.gradient)
                            .frame(width: 8, height: 8)
                    }
                }
                .padding(.horizontal, 5)
                .padding(.vertical, 3)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.bottom, 3)
            }
        }
    }
}

#Preview {
    SettingsView()
        .modelContainer(for: ClipboardItem.self, inMemory: true)
}
