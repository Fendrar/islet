// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The rules of Islet's return to Contacts Only, apart from the system they touch.
enum AirDropAutoOffSupport {
    static let idleLimit: TimeInterval = 15 * 60
    /// sharingd's receiving modes are "Off", "Contacts Only" and "Everyone";
    /// with none saved it receives from contacts.
    static let everyoneMode = "Everyone"
    static let contactsMode = "Contacts Only"

    /// Only "Everyone" is narrowed. Contacts Only stays, so the user's own
    /// devices always find the Mac, and off stays as the user's choice.
    static func isOpenToEveryone(_ mode: String?) -> Bool { mode == everyoneMode }

    /// When the quiet spell now counts from. It starts over when AirDrop is
    /// found newly open to everyone, and when Downloads changes, where
    /// everything AirDrop receives lands.
    static func activeSince(previous: Date?, downloadsChanged: Bool, now: Date) -> Date {
        guard let previous, !downloadsChanged else { return now }
        return previous
    }

    static func shouldNarrow(activeSince: Date, now: Date) -> Bool {
        now.timeIntervalSince(activeSince) >= idleLimit
    }
}
