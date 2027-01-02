// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import CoreGraphics
import Foundation

/// The windows on screen when their description showed no overview. The same
/// windows still show none, so they need no describing again.
struct NotchOverviewRuling {
    /// The answer is checked in full this often even if no window changed.
    static let lifetime: TimeInterval = 2
    static let none = NotchOverviewRuling(windows: [], at: -.infinity)

    private let windows: [CGWindowID]
    private let time: TimeInterval

    init(windows: [CGWindowID], at time: TimeInterval) {
        self.windows = windows
        self.time = time
    }

    /// Whether it still holds for `listed`. Without a list nothing is known,
    /// and the windows have to be described.
    func stands(for listed: [CGWindowID], at now: TimeInterval) -> Bool {
        !listed.isEmpty && listed == windows && now >= time && now - time < Self.lifetime
    }
}

/// The numbers of the windows on screen, front to back, without the names,
/// frames and owners that make the full list slow to put together.
enum NotchWindowNumbers {
    private typealias List = @convention(c) (UInt32, CGWindowID) -> Unmanaged<CFArray>?

    /// Core Graphics declares it for C only: the array holds bare numbers,
    /// not objects, which Swift cannot bridge.
    private static let list: List? = {
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreate") else { return nil }
        return unsafeBitCast(symbol, to: List.self)
    }()

    static func onScreen() -> [CGWindowID] {
        guard let array = list?(CGWindowListOption.optionOnScreenOnly.rawValue, kCGNullWindowID)?.takeRetainedValue()
        else { return [] }
        return (0..<CFArrayGetCount(array)).map {
            CGWindowID(truncatingIfNeeded: UInt(bitPattern: CFArrayGetValueAtIndex(array, $0)))
        }
    }
}
