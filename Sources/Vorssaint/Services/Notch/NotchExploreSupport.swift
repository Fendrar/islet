// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// One tile in Explore besides the island's own pages: a tool from the menu
/// panel, opened on its own in the island, or Settings.
enum NotchExploreExtra: Hashable {
    case utility(String)
    case panel(PanelSectionID)
    case action(NotchExploreAction)
    case settings
}

/// Personal build: a tile of the Utilities grid that does one thing at once
/// and opens no page.
enum NotchExploreAction: String, CaseIterable {
    case fitWindow, normalMode
}

/// Any tile of Explore: one of the island's pages, or another tile.
enum NotchExploreTile: Hashable {
    case module(NotchModule)
    case extra(NotchExploreExtra)

    var usageID: String {
        switch self {
        case .module(let module): return "module." + module.rawValue
        case .extra(.utility(let id)): return "utility." + id
        case .extra(.panel(let section)): return "panel." + section.rawValue
        case .extra(.action(let action)): return "action." + action.rawValue
        case .extra(.settings): return "settings"
        }
    }
}

/// The personal build puts the tiles used most first, in Explore and in the
/// Utilities grid. Each use adds a point that halves every two weeks, so a
/// habit that changes reorders the tiles within days, and ties keep the
/// usual order.
enum NotchUsageRanking {
    static let key = "personalTileUsage"
    static let halfLife: TimeInterval = 14 * 24 * 60 * 60

    /// The standard store's scores, read once: every render of Explore
    /// sorts by them.
    private static var cache: [String: [Double]]?

    private static func scores(in defaults: UserDefaults) -> [String: [Double]] {
        if defaults === UserDefaults.standard, let cache { return cache }
        let all = defaults.dictionary(forKey: key) as? [String: [Double]] ?? [:]
        if defaults === UserDefaults.standard { cache = all }
        return all
    }

    static func record(_ id: String, in defaults: UserDefaults = .standard, now: Date = Date()) {
        guard NotchExploreSupport.isEnabled else { return }
        var all = scores(in: defaults)
        let time = now.timeIntervalSinceReferenceDate
        all[id] = [score(all[id], at: time) + 1, time]
        defaults.set(all, forKey: key)
        if defaults === UserDefaults.standard { cache = all }
    }

    static func sorted<Item>(_ items: [Item], in defaults: UserDefaults = .standard, now: Date = Date(),
                             id: (Item) -> String) -> [Item] {
        guard NotchExploreSupport.isEnabled, items.count > 1 else { return items }
        let all = scores(in: defaults)
        guard !all.isEmpty else { return items }
        let time = now.timeIntervalSinceReferenceDate
        let scored = items.enumerated().map { (offset: $0.offset, item: $0.element, score: score(all[id($0.element)], at: time)) }
        return scored.sorted { $0.score != $1.score ? $0.score > $1.score : $0.offset < $1.offset }.map(\.item)
    }

    private static func score(_ entry: [Double]?, at time: Double) -> Double {
        guard let entry, entry.count == 2 else { return 0 }
        return entry[0] * pow(0.5, max(0, time - entry[1]) / halfLife)
    }
}

/// The personal build's Explore: no page the home already offers, the menu
/// panel's tools as tiles of their own, and Settings, so Explore is the one
/// menu besides the home page.
enum NotchExploreSupport {
    #if VORSSAINT_PERSONAL
    static let isEnabled = true
    #else
    static let isEnabled = false
    #endif

    /// Pages Explore leaves out: the home and the shortcuts under its player.
    static func hidesModule(_ module: NotchModule, in defaults: UserDefaults = .standard) -> Bool {
        guard isEnabled else { return false }
        // Messages arrive in the island and stay in Notification Center;
        // the island keeps no list of its own to visit.
        if module == .notifications { return true }
        let home = NotchHomeSupport.home
        if module == home { return true }
        if home == .music, NotchMusicShortcutSupport.isEnabled,
           NotchMusicShortcutSupport.destinations(in: defaults).contains(module) { return true }
        return false
    }

    /// One of the menu panel's utilities: the same ones, in the same order,
    /// shown while their feature is installed and the panel shows them.
    private struct Utility {
        let id: String
        let feature: AppFeature
        let visibilityKey: String
        let symbol: String
        let tint: Color
    }

    private static let utilities: [Utility] = [
        Utility(id: "uninstaller", feature: .uninstaller, visibilityKey: DefaultsKey.panelUtilityUninstaller,
                symbol: "trash", tint: .red),
        Utility(id: "cleaner", feature: .cleaner, visibilityKey: DefaultsKey.panelUtilityCleaner,
                symbol: "sparkle", tint: .purple),
        Utility(id: "cleaning", feature: .cleaningMode, visibilityKey: DefaultsKey.panelUtilityCleaning,
                symbol: "keyboard", tint: .teal),
        Utility(id: "homebrew", feature: .homebrew, visibilityKey: DefaultsKey.panelUtilityHomebrew,
                symbol: "shippingbox", tint: .brown),
        Utility(id: "appUpdates", feature: .appUpdates, visibilityKey: DefaultsKey.panelUtilityAppUpdates,
                symbol: "arrow.down.app", tint: .blue),
        Utility(id: "windowLayout", feature: .windowLayout, visibilityKey: DefaultsKey.panelUtilityWindowLayout,
                symbol: "rectangle.3.group", tint: .cyan),
        Utility(id: "commandBar", feature: .commandBar, visibilityKey: DefaultsKey.panelUtilityCommandBar,
                symbol: "command", tint: .pink),
        Utility(id: "cleanURL", feature: .urlCleaner, visibilityKey: DefaultsKey.panelUtilityURLCleaner,
                symbol: "link", tint: .mint),
        Utility(id: "portManager", feature: .portManager, visibilityKey: DefaultsKey.panelUtilityPortManager,
                symbol: "network", tint: .indigo),
    ]

    private static func utility(_ id: String) -> Utility? { utilities.first { $0.id == id } }

    /// Every tool the Utilities grid shows, for Explore's search to reach
    /// directly.
    static func tools(in defaults: UserDefaults = .standard) -> [NotchExploreExtra] {
        utilities.filter { utility in
            utility.feature.isAvailable(in: defaults)
                && (defaults.object(forKey: utility.visibilityKey) as? Bool ?? true)
        }.map { NotchExploreExtra.utility($0.id) }
    }

    /// The Utilities grid's own buttons, after the menu panel's tools.
    static func actions(in defaults: UserDefaults = .standard) -> [NotchExploreAction] {
        guard isEnabled else { return [] }
        return NotchExploreAction.allCases.filter { action in
            action != .fitWindow || AppFeature.windowMaximizer.isAvailable(in: defaults)
        }
    }

    /// What Explore's search reaches inside Utilities, besides its own tiles.
    static func insideUtilities(in defaults: UserDefaults = .standard) -> [NotchExploreExtra] {
        let tools = tools(in: defaults)
        return tools.isEmpty ? [] : tools + actions(in: defaults).map { .action($0) }
    }

    static func extras(in defaults: UserDefaults = .standard) -> [NotchExploreExtra] {
        let tools = tools(in: defaults)
        // One Utilities tile gathers every tool, so Explore stays short; it
        // opens them as a grid of their own.
        let folder: [NotchExploreExtra] = tools.isEmpty ? [] : [.panel(.utilities)]
        let sections = [PanelSectionID.toggles, .keepAwake, .wallpaper]
            .filter(PanelLayout.isVisibleInPanel).map { NotchExploreExtra.panel($0) }
        // With no tool installed there is no Utilities page to hold them.
        let actions = tools.isEmpty ? actions(in: defaults).map { NotchExploreExtra.action($0) } : []
        return folder + sections + actions + [.settings]
    }

    /// Utilities that act at once instead of opening a page.
    static func performsDirectly(_ id: String) -> Bool { ["cleaning", "commandBar"].contains(id) }

    static func title(_ extra: NotchExploreExtra, language: AppLanguage) -> String {
        let s = L10n.shared.s
        switch extra {
        case .utility(let id):
            if id == "cleaning" { return s.cleaningMenuItem }
            return utility(id)?.feature.hubTitle(s, hub: FeatureStrings.hub(language), language: language) ?? id
        case .panel(let section): return section.title(s)
        case .action(.fitWindow): return WindowSideSpaceStrings.localized(language).title
        case .action(.normalMode): return InputDefaultsStrings.localized(language).title
        case .settings: return s.menuSettings
        }
    }

    /// What a button of the Utilities grid does, in a line.
    static func caption(_ action: NotchExploreAction, language: AppLanguage) -> String {
        switch action {
        case .fitWindow: return WindowSideSpaceStrings.localized(language).tile
        case .normalMode: return InputDefaultsStrings.localized(language).tile
        }
    }

    static func symbol(_ extra: NotchExploreExtra) -> String {
        switch extra {
        case .utility(let id): return utility(id)?.symbol ?? "wrench.and.screwdriver"
        case .panel(let section): return section.symbolName
        case .action(.fitWindow): return "rectangle.righthalf.inset.filled"
        case .action(.normalMode): return "arrow.uturn.backward"
        case .settings: return "gearshape"
        }
    }

    static func tint(_ extra: NotchExploreExtra) -> Color {
        switch extra {
        case .utility(let id): return utility(id)?.tint ?? .gray
        case .panel(let section): return section == .utilities ? .indigo : .orange
        case .action(let action): return action == .fitWindow ? .cyan : .mint
        case .settings: return .gray
        }
    }
}
