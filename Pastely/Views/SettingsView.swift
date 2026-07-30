//
//  SettingsView.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import SwiftUI
import SwiftData
import ServiceManagement

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allItems: [ClipboardItem]

    @AppStorage("maxHistoryItems") private var maxHistoryItems: Int = 500
    @AppStorage("autoDeleteDays") private var autoDeleteDays: Int = 0
    @AppStorage("launchAtLogin") private var launchAtLogin: Bool = false
    @AppStorage("rememberHistorySearch") private var rememberHistorySearch = false
    @AppStorage("rememberHistoryScrollPosition") private var rememberHistoryScrollPosition = false
    @AppStorage("historyWindowPosition") private var historyWindowPosition = HistoryWindowPosition.bottom.rawValue
    @AppStorage("historyWindowAnimation") private var historyWindowAnimation = HistoryWindowAnimation.scale.rawValue
    @AppStorage("historyWindowStyle") private var historyWindowStyle = HistoryWindowStyle.floating.rawValue

    var body: some View {
        Form {
            Section("History Limits") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Maximum items:")
                        Spacer()
                        Text("\(maxHistoryItems)")
                            .foregroundStyle(.secondary)
                    }

                    Slider(value: Binding(
                        get: { Double(maxHistoryItems) },
                        set: { maxHistoryItems = Int($0) }
                    ), in: 50...10000, step: 50)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Auto-delete after:")
                        Spacer()
                        Text(autoDeleteDays == 0 ? "Never" : "\(autoDeleteDays) days")
                            .foregroundStyle(.secondary)
                    }

                    Slider(value: Binding(
                        get: { Double(autoDeleteDays) },
                        set: { autoDeleteDays = Int($0) }
                    ), in: 0...365, step: 1)

                    Text("Set to 0 to disable automatic deletion")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("History Window") {
                Picker("Style", selection: $historyWindowStyle) {
                    ForEach(HistoryWindowStyle.allCases) { style in
                        Text(style.displayName).tag(style.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Position", selection: $historyWindowPosition) {
                    ForEach(HistoryWindowPosition.allCases) { position in
                        Text(position.displayName).tag(position.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Animation", selection: $historyWindowAnimation) {
                    ForEach(HistoryWindowAnimation.allCases) { animation in
                        Text(animation.displayName).tag(animation.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                Toggle("Remember search query", isOn: $rememberHistorySearch)
                Toggle("Remember scroll position", isOn: $rememberHistoryScrollPosition)

                Text("Choose which parts of the history window are restored when it reopens.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Startup") {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { oldValue, newValue in
                        setLaunchAtLogin(enabled: newValue)
                    }
                    .onAppear {
                        checkLaunchAtLoginStatus()
                    }
            }

            Section("Storage") {
                HStack {
                    Text("Total items:")
                    Spacer()
                    Text("\(allItems.count)")
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Text("Storage used:")
                    Spacer()
                    Text(calculateStorageSize())
                        .foregroundStyle(.secondary)
                }

                Button(role: .destructive) {
                    clearAllHistory()
                } label: {
                    Label("Clear All History", systemImage: "trash")
                }
            }

            Section("About") {
                HStack {
                    Text("Version:")
                    Spacer()
                    Text("1.0.0")
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Text("Clipboard monitoring:")
                    Spacer()
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 8, height: 8)
                        Text("Active")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 450, height: 500)
        .onAppear {
            dismissHistoryWindow()
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    dismissHistoryWindow()
                }
        )
        .onChange(of: historyWindowStyle) { _, _ in
            dismissHistoryWindow()
        }
        .onChange(of: historyWindowPosition) { _, _ in
            dismissHistoryWindow()
        }
    }

    private func dismissHistoryWindow() {
        ClipboardHistoryWindowManager.shared.hideWindow()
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
                        print("DEBUG: App is already registered for login")
                        return
                    }
                    try SMAppService.mainApp.register()
                    print("DEBUG: Successfully registered for launch at login")
                } else {
                    if SMAppService.mainApp.status == .notRegistered {
                         print("DEBUG: App is already unregistered")
                         return
                    }
                    try SMAppService.mainApp.unregister()
                    print("DEBUG: Successfully unregistered from launch at login")
                }
            } catch {
                print("DEBUG: Failed to update launch at login setting: \(error)")
                // Revert toggle if failed
                DispatchQueue.main.async {
                    self.launchAtLogin = !enabled
                }
            }
        }
    }
}

#Preview {
    SettingsView()
        .modelContainer(for: ClipboardItem.self, inMemory: true)
}
