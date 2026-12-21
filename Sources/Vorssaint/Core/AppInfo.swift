// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Static identity of the app, shared by UI, notifications and tooling.
enum AppInfo {
    /// Islet, this fork's own build, with its own name, icon and bundle id
    /// as TRADEMARKS.md asks of unofficial builds; its Developer build too.
    static let isletBundleIdentifier = "io.github.comtex765.islet"
    static let isletRepositoryURL = URL(string: "https://github.com/Fendrar/islet")!
    static var isIsletBuild: Bool {
        (Bundle.main.bundleIdentifier ?? "").hasPrefix(isletBundleIdentifier)
    }

    static var name: String { isIsletBuild ? "Islet" : "Vorssaint" }
    static let copyright = "© 2026 Vorssaint"
    static var websiteURL: URL { isIsletBuild ? isletRepositoryURL : URL(string: "https://vorssaint.com")! }
    static var repositoryURL: URL {
        isIsletBuild ? isletRepositoryURL : URL(string: "https://github.com/vorssaint/vorssaint-utils")!
    }
    static let coffeeURL = URL(string: "https://buymeacoffee.com/vorssaint")!
    static let discordURL = URL(string: "https://discord.gg/M6BwWH4BJp")!
    static let socialURL = URL(string: "https://x.com/vorssaint")!

    /// The bundle version. The fallback only applies to the bare binary
    /// (e.g. `--selftest`), never the shipped app, which reads its Info.plist.
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    /// Islet's own version, the date of its release (2026.12.20), with "+3"
    /// for three commits made since. build.sh stamps it into Islet builds
    /// only; `version` stays the Vorssaint release Islet builds on, which
    /// the update prompts compare.
    static var isletVersion: String? {
        Bundle.main.object(forInfoDictionaryKey: "IsletVersion") as? String
    }

    /// True for the local "Vorssaint (Developer)" build (bundle id ends in `.dev`).
    /// It is never published and never auto-updates; all work is tested here first.
    static var isDeveloperBuild: Bool {
        (Bundle.main.bundleIdentifier ?? "").hasSuffix(".dev")
    }

    /// The personal build never takes the official app's updates, which
    /// would replace it with the upstream app.
    static var isPersonalBuild: Bool {
        (Bundle.main.bundleIdentifier ?? "").hasSuffix(".personal") || (isIsletBuild && !isDeveloperBuild)
    }

    /// True when the current version is a pre-release (e.g. 3.3.4-beta.1 or 3.3.4-rc.1).
    static var isBeta: Bool {
        if isDeveloperBuild && UserDefaults.standard.bool(forKey: DefaultsKey.simulateBetaUI) {
            return true
        }
        let v = version.lowercased()
        return v.contains("-beta") || v.contains("-rc") || v.contains("-alpha")
    }

    /// The git commit a Developer build was compiled from, e.g. "ed2ebba · 2026-06-15 21:30"
    /// (or with a "-dirty" suffix on the SHA for uncommitted changes). build.sh stamps
    /// this into the Developer bundle only, so you can confirm at a glance that the
    /// running dev app matches the source you are about to change. nil in the official app.
    static var buildCommit: String? {
        Bundle.main.object(forInfoDictionaryKey: "VorssaintBuildCommit") as? String
    }
}
