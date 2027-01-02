// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import CoreGraphics
import Foundation
import SwiftUI

enum NotchGlassRunsTests {
    static func run(_ suite: TestSuite) {
        typealias Runs = NotchGlassRuns
        typealias Run = Runs.Run
        suite.expect(Runs.runs([]).isEmpty, "an empty row has no stretches")
        suite.expect(Runs.runs([true, true, true]) == [Run(range: 0..<3, buttons: true)],
                     "three buttons side by side share one capsule")
        let mixed = Runs.runs([false, true, true, false, true])
        suite.expect(mixed == [Run(range: 0..<1, buttons: false), Run(range: 1..<3, buttons: true),
                               Run(range: 3..<4, buttons: false), Run(range: 4..<5, buttons: true)],
                     "anything else in the row breaks the buttons into separate stretches")
        suite.expect(mixed.map(\.capsule) == [false, true, false, false],
                     "a button on its own keeps its round plate rather than a capsule")
        suite.expect(Runs.runs([false, false]) == [Run(range: 0..<2, buttons: false)],
                     "a row without buttons takes no glass")
        for count in 2...7 {
            suite.expect(Runs.capsuleWidth(buttons: count) <= CGFloat(count) * 34 - 6,
                         "a capsule of \(count) buttons fits where they fitted 6 points apart")
        }
        lip(suite)
    }

    /// The light the island's lip lets through never reaches the camera's row.
    private static func lip(_ suite: TestSuite) {
        for strip in [0, 0.12, 0.3, 0.6, 1] {
            let stops = NotchDropGlass.lipStops(strip: strip, clearing: 0.8)
            suite.expect(stops.first?.color == .black.opacity(0) && (stops.first?.location ?? 0) >= min(strip, 0.6),
                         "the lip stays shut beside the camera with a strip of \(strip)")
            suite.expect(zip(stops, stops.dropFirst()).allSatisfy { $0.location <= $1.location }
                            && stops.allSatisfy { (0...1).contains($0.location) },
                         "the lip opens downward, inside the island, with a strip of \(strip)")
            suite.expect(stops.last?.color == .black.opacity(0.8), "the lower lip is open whole")
        }
        let hanging = CGRect(x: 300, y: 0, width: 500, height: 292)
        let lens = NotchDropGlass.lensRect(outline: hanging)
        let shoulder = NotchLayout.shoulder(height: hanging.height)
        suite.expect(lens.minX == hanging.minX + shoulder && lens.maxX == hanging.maxX - shoulder
                        && lens.maxY == hanging.maxY && lens.minY < -NotchLayout.surfaceRadius(height: hanging.height),
                     "the lens bends light at the island's sides and lower edge, and never under the camera")
        let floating = CGRect(x: 300, y: 6, width: 500, height: 292)
        suite.expect(NotchDropGlass.lensRect(outline: floating) == floating, "a floating island is a lens all round")
        suite.expect(NotchDropGlass.lensRect(outline: CGRect(x: 0, y: 0, width: 4, height: 200)).width >= 0,
                     "the lens of an island just opening is never inside out")
        suite.expect(NotchDropGlass.blur(clarity: 1) == 4 && NotchDropGlass.blur(clarity: 0) == 24
                        && NotchDropGlass.blur(clarity: 7) == 4,
                     "the clearest glass still keeps a page's text from being read")
        let overWhite = 1 - NotchDropGlass.tint(clarity: 1)
        let luminance = pow((overWhite + 0.055) / 1.055, 2.4)
        suite.expect(1.05 / (luminance + 0.05) > 3, "white text stands out over a white page at full clarity")
        suite.expect(NotchDropGlass.tint(clarity: 0) > NotchDropGlass.tint(clarity: 1), "less clarity is darker glass")
        suite.expect(NotchDropGlass.lipClearing(contrast: .increased) == 0,
                     "Increase Contrast keeps the island's tint up to its outline")
    }
}
