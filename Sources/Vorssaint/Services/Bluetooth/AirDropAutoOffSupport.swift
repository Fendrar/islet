// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The rules of Islet's AirDrop switch-off, apart from the system they touch.
enum AirDropAutoOffSupport {
    static let idleLimit: TimeInterval = 15 * 60
    /// sharingd's receiving modes are "Off", "Contacts Only" and "Everyone";
    /// with none saved it receives from contacts.
    static let offMode = "Off"

    static func isReceiving(_ mode: String?) -> Bool { mode != offMode }

    /// When the quiet spell now counts from. It starts over when AirDrop is
    /// found receiving after being off (or for the first time), and when
    /// Downloads changes, where everything AirDrop receives lands.
    static func activeSince(previous: Date?, downloadsChanged: Bool, now: Date) -> Date {
        guard let previous, !downloadsChanged else { return now }
        return previous
    }

    static func shouldTurnOff(activeSince: Date, now: Date) -> Bool {
        now.timeIntervalSince(activeSince) >= idleLimit
    }
}
