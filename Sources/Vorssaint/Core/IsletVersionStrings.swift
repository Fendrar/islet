// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Islet's About line under its own version: the Vorssaint release it builds on.
struct IsletVersionStrings {
    let basedOnFormat: String

    static func localized(_ language: AppLanguage) -> IsletVersionStrings {
        language == .es ? spanish : english
    }

    /// The official app's name, written in lowercase so Tools/islet-sources.py,
    /// which turns Vorssaint into Islet in every text, leaves this one: here
    /// it names the release Islet builds on, not the app.
    static let upstreamName = "vorssaint".capitalized

    static let english = IsletVersionStrings(basedOnFormat: "Based on %@ %@")
    static let spanish = IsletVersionStrings(basedOnFormat: "Basada en %@ %@")

    func basedOn(_ version: String) -> String {
        String(format: basedOnFormat, Self.upstreamName, version)
    }
}
