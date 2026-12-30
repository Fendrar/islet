// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import CoreGraphics

/// Personal build: where a window goes when it leaves a strip free at the
/// left edge and takes everything else, up to the right edge.
enum WindowSideSpaceSupport {
    static let defaultLeading = 215
    static let leadingRange = 0...900
    /// The least a window is left with, on a display too narrow for the strip.
    static let minimumWidth: CGFloat = 480

    static func sanitizedLeading(_ value: Int) -> Int {
        min(max(value, leadingRange.lowerBound), leadingRange.upperBound)
    }

    static func rect(in visibleFrame: CGRect, leading: Int) -> CGRect {
        let room = max(0, visibleFrame.width - minimumWidth)
        let strip = min(CGFloat(sanitizedLeading(leading)), room)
        return CGRect(x: visibleFrame.minX + strip, y: visibleFrame.minY,
                      width: visibleFrame.width - strip, height: visibleFrame.height).integral
    }
}
