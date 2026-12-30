// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

/// Personal build: the button and the shortcut that fit the front window
/// beside the strip `WindowSideSpaceSupport` leaves free. It moves windows
/// through Window Layout, which works whether or not that tool is installed.
final class WindowSideSpaceService: ObservableObject {
    static let shared = WindowSideSpaceService()

    @Published private(set) var shortcutRegistrationFailed = false

    private let hotkey = QuickToolHotkey(id: 82)

    static var isAvailable: Bool { NotchHomeSupport.isEnabled && AppFeature.windowMaximizer.isAvailable }

    private init() {
        hotkey.onPress = { [weak self] in self?.perform() }
    }

    func syncWithPreferences() {
        #if VORSSAINT_PERSONAL
        let shortcut = GlobalShortcutRole.windowSideSpace.assignedShortcut()
        shortcutRegistrationFailed = !hotkey.sync(enabled: Self.isAvailable && shortcut != nil,
                                                  shortcut: shortcut ?? .windowSideSpaceDefault,
                                                  storageKey: DefaultsKey.windowSideSpaceShortcut)
        #endif
    }

    func perform() {
        let leading = UserDefaults.standard.integer(forKey: DefaultsKey.windowSideSpaceLeading)
        guard case .failure(let error) = WindowLayoutService.shared.toggleSideSpace(leading: leading) else { return }
        if error == .missingAccessibility { Permissions.shared.requestAccessibility(); return }
        // On macOS 27.3 the app in front can be one Islet was not allowed to control.
        if case .appAccessDenied(let name) = error {
            NotchService.shared.showIsletNotice("\(name) · \(L10n.shared.s.permissionRequired)", symbol: "hand.raised")
            return
        }
        NotchService.shared.showIsletNotice(WindowSideSpaceStrings.localized(L10n.shared.language).noWindow,
                                            symbol: "macwindow")
    }
}
