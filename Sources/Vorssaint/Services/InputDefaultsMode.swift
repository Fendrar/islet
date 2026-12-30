// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Combine

/// Turns normal mode on and off from the island and from Settings.
final class InputDefaultsMode: ObservableObject {
    static let shared = InputDefaultsMode()

    @Published private(set) var isOn = false

    func toggle() { set(!isOn) }

    func set(_ on: Bool) {
        guard NotchHomeSupport.isEnabled, on != isOn else { return }
        InputDefaultsSupport.set(on)
        isOn = on
        FeatureRuntime.shared.sync(InputDefaultsSupport.features)
        KeyRemapService.shared.syncWithPreferences()
        let text = InputDefaultsStrings.localized(L10n.shared.language)
        NotchService.shared.showIsletNotice(on ? text.turnedOn : text.turnedOff,
                                            symbol: on ? "arrow.uturn.backward" : "keyboard")
    }
}
