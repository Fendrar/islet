// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI
import UniformTypeIdentifiers

struct AppPickerView: View {
    @ObservedObject private var l10n = L10n.shared
    @State private var apps: [InstalledApps.InstalledApp] = []
    @State private var query = ""
    @State private var isLoading = false
    @State private var isBrowsingApplications = false
    @State private var hovered: URL?
    @FocusState private var searchFocused: Bool
    @State private var sortOrder = AppListSort.name
    @State private var usageCancellation = CleanerSupport.ScanCancellation()
    /// Whether the picker is on screen, so a list that finishes loading after
    /// it was closed does not start measuring for nobody.
    @State private var isOnScreen = false

    var compact = false
    /// Lives inside another view as its main content: no title or Cancel,
    /// a large search field that takes the keyboard, larger rows, and Return
    /// picks the first match.
    var embedded = false
    var canBrowseApplications = false
    /// Whether a program that is not packaged as an app may be chosen too.
    /// Only the lists that can recognize one at runtime ask for this: offering
    /// it anywhere else would take an entry that never matches anything
    /// (issue #1009).
    var acceptsExecutables = false
    /// What a list that leaves some apps out says when nothing shows, so a
    /// missing app reads as a rule rather than a fault.
    var emptyNote: String? = nil
    /// Shows each app's size and, on hover, when it was last opened. Measuring
    /// reads every bundle, so only the uninstaller asks for it.
    var showsUsage = false
    var loadApps: () -> [InstalledApps.InstalledApp] = { InstalledApps.installedApplications() }
    var onCancel: () -> Void
    var onSelect: (URL) -> Void
    var onSelectApp: ((InstalledApps.InstalledApp) -> Void)? = nil

    init(compact: Bool = false,
         embedded: Bool = false,
         canBrowseApplications: Bool = false,
         acceptsExecutables: Bool = false,
         emptyNote: String? = nil,
         showsUsage: Bool = false,
         onCancel: @escaping () -> Void,
         onSelect: @escaping (URL) -> Void,
         onSelectApp: ((InstalledApps.InstalledApp) -> Void)? = nil,
         loadApps: @escaping () -> [InstalledApps.InstalledApp] = { InstalledApps.installedApplications() }) {
        self.compact = compact
        self.embedded = embedded
        self.canBrowseApplications = canBrowseApplications
        self.acceptsExecutables = acceptsExecutables
        self.emptyNote = emptyNote
        self.showsUsage = showsUsage
        self.onCancel = onCancel
        self.onSelect = onSelect
        self.onSelectApp = onSelectApp
        self.loadApps = loadApps
    }

    private var filteredApps: [InstalledApps.InstalledApp] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let sorted = showsUsage ? AppListSort.sorted(apps, by: sortOrder) : apps
        guard !trimmed.isEmpty else { return sorted }
        return sorted.filter { app in
            app.name.localizedCaseInsensitiveContains(trimmed)
                || (app.bundleID?.localizedCaseInsensitiveContains(trimmed) ?? false)
                || (app.identity?.localizedCaseInsensitiveContains(trimmed) ?? false)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: embedded ? 10 : compact ? 9 : 12) {
            if embedded {
                embeddedSearch
            } else {
                header
                TextField(l10n.s.uninstallerPickerSearch, text: $query)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: compact ? 11 : 13))
            }
            if showsUsage {
                Picker("", selection: $sortOrder) {
                    Text(l10n.s.uninstallerSortName).tag(AppListSort.name)
                    Text(l10n.s.uninstallerSortSize).tag(AppListSort.size)
                    Text(l10n.s.uninstallerSortLastUsed).tag(AppListSort.lastUsed)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(compact ? .small : .regular)
            }
            appList
        }
        .padding(embedded ? 0 : compact ? 10 : 18)
        .frame(width: compact || embedded ? nil : 520, height: compact || embedded ? nil : 560)
        .onAppear {
            isOnScreen = true
            loadAppsIfNeeded()
        }
        .onDisappear {
            isOnScreen = false
            usageCancellation.cancel()
        }
        .fileImporter(isPresented: $isBrowsingApplications,
                      allowedContentTypes: acceptsExecutables
                          ? [.applicationBundle, .executable, .unixExecutable]
                          : [.applicationBundle]) { result in
            guard let url = try? result.get() else { return }
            onSelect(url)
        }
    }

    /// A large field with a magnifier, focused as soon as it shows.
    private var embeddedSearch: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
            TextField(l10n.s.uninstallerPickerSearch, text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .focused($searchFocused)
                .onSubmit {
                    guard let first = filteredApps.first else { return }
                    choose(first)
                }
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
        .modifier(NotchControlSurface(cornerRadius: 20, interactive: false))
        .onAppear { DispatchQueue.main.async { searchFocused = true } }
    }

    private func choose(_ app: InstalledApps.InstalledApp) {
        if let onSelectApp { onSelectApp(app) } else { onSelect(app.url) }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text(l10n.s.uninstallerPickerTitle)
                .font(.system(size: compact ? 12 : 16, weight: .semibold))
            Spacer()
            if canBrowseApplications {
                Button {
                    isBrowsingApplications = true
                } label: {
                    Label(l10n.s.uninstallerChoose, systemImage: "folder")
                }
                .controlSize(compact ? .small : .regular)
            }
            Button(l10n.s.uninstallerCancel, action: onCancel)
                .controlSize(compact ? .small : .regular)
        }
    }

    @ViewBuilder
    private var appList: some View {
        let apps = filteredApps
        if isLoading {
            VStack(spacing: 8) {
                ProgressView()
                    .controlSize(compact ? .small : .regular)
                Text(l10n.s.uninstallerScanning)
                    .font(.system(size: compact ? 11 : 13))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: compact ? 150 : 360)
        } else if apps.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "app.dashed")
                    .font(.system(size: compact ? 24 : 34, weight: .light))
                    .foregroundStyle(.secondary)
                Text(l10n.s.uninstallerPickerEmpty)
                    .font(.system(size: compact ? 11 : 13))
                    .foregroundStyle(.secondary)
                if let emptyNote {
                    Text(emptyNote)
                        .font(.system(size: compact ? 10 : 11))
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, compact ? 6 : 24)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: compact ? 150 : 360)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(apps) { app in
                        Button {
                            choose(app)
                        } label: {
                            AppPickerRow(app: app, compact: compact, large: embedded,
                                         highlighted: embedded && (hovered == app.url
                                             || (hovered == nil && !query.isEmpty && app.url == apps.first?.url)),
                                         showsUsage: showsUsage)
                        }
                        .buttonStyle(.plain)
                        .onHover { inside in
                            if inside { hovered = app.url } else if hovered == app.url { hovered = nil }
                        }
                        .help(lastUsedHelp(for: app))
                    }
                }
                .padding(.vertical, 3)
            }
            // The uninstaller shows about three apps; the rest scroll.
            .frame(height: embedded ? 156 : compact ? 235 : nil)
        }
    }

    private func lastUsedHelp(for app: InstalledApps.InstalledApp) -> String {
        guard showsUsage, let usage = app.usage else { return "" }
        guard let lastUsed = usage.lastUsed else { return l10n.s.uninstallerNeverUsed }
        return String(format: l10n.s.uninstallerLastUsedFormat,
                      lastUsed.formatted(date: .abbreviated, time: .shortened))
    }

    private func loadAppsIfNeeded() {
        guard !isLoading else { return }
        if !apps.isEmpty {
            // Coming back to a list whose measuring was stopped: finish it.
            let unmeasured = apps.filter { $0.usage == nil }
            if showsUsage, !unmeasured.isEmpty { measureUsage(of: unmeasured) }
            return
        }
        isLoading = true
        DispatchQueue.global(qos: .userInitiated).async {
            // The uninstaller's search also offers other Vorssaint builds,
            // which it removes by their own exact names.
            let loaded = embedded
                ? (loadApps() + SiblingVorssaintUninstall.installedSiblings())
                    .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                : loadApps()
            DispatchQueue.main.async {
                apps = loaded
                isLoading = false
                if showsUsage, isOnScreen { measureUsage(of: loaded) }
            }
        }
    }

    /// Fills in sizes and last-used dates after the list is already on screen,
    /// a few apps at a time, so a big Applications folder never holds it up.
    private func measureUsage(of loaded: [InstalledApps.InstalledApp]) {
        usageCancellation.cancel()
        usageCancellation = CleanerSupport.ScanCancellation()
        let cancellation = usageCancellation
        DispatchQueue.global(qos: .utility).async {
            InstalledApps.measureUsage(of: loaded, cancel: cancellation) { batch in
                DispatchQueue.main.async {
                    guard !cancellation.isCancelled else { return }
                    for index in apps.indices {
                        if let usage = batch[apps[index].id] { apps[index].usage = usage }
                    }
                }
            }
        }
    }
}

private struct AppPickerRow: View {
    @ObservedObject private var l10n = L10n.shared
    let app: InstalledApps.InstalledApp
    var compact: Bool
    var large = false
    var highlighted = false
    var showsUsage = false

    var body: some View {
        HStack(spacing: large ? 12 : compact ? 7 : 10) {
            Image(nsImage: app.icon)
                .resizable()
                .frame(width: large ? 34 : compact ? 20 : 28, height: large ? 34 : compact ? 20 : 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                let location = app.identity.flatMap(InstalledApps.location(for:))
                Text(app.name)
                    .font(.system(size: large ? 14 : compact ? 11 : 13, weight: .medium))
                    .lineLimit(1)
                Text(location ?? app.bundleID ?? app.url.path)
                    .font(.system(size: large ? 11 : compact ? 9 : 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(location == nil ? .middle : .head)
            }
            Spacer(minLength: 0)
            if showsUsage {
                if let usage = app.usage {
                    Text(usage.size.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) }
                         ?? l10n.s.uninstallerSizeUnavailable)
                        .font(.system(size: compact ? 10 : 11.5))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                } else {
                    ProgressView().controlSize(.mini)
                }
            }
        }
        .contentShape(Rectangle())
        .padding(.horizontal, compact ? 5 : 8)
        .padding(.vertical, large ? 6 : compact ? 5 : 7)
        .background {
            RoundedRectangle(cornerRadius: large ? 10 : 6, style: .continuous)
                .fill(Color.primary.opacity(highlighted ? 0.1 : 0.001))
        }
    }
}
