// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Personal build: normal mode, in which the keyboard and the mouse work as
/// on any Mac. It only sets Islet's own changes aside: each service that
/// makes one asks here before starting, and nothing saved is touched. It
/// lasts until it is turned off or Islet quits, so it can never be left on
/// by mistake across a restart.
enum InputDefaultsSupport {
    /// Main thread, like the services that read it.
    private(set) static var isOn = false

    static func set(_ on: Bool) { isOn = on }

    /// Every feature that changes what a key, a click or a scroll does. The
    /// key rules are not a feature of their own and are synced apart.
    static let features: [AppFeature] = [
        .scrollInverter, .scrollHorizontal, .scrollZoom, .linearScroll, .scrollSpeed, .smoothScroll,
        .mouseButtonShortcuts, .mouseNavigation, .middleClick, .mouseAcceleration, .focusFollowsMouse, .superKey,
    ]
}
