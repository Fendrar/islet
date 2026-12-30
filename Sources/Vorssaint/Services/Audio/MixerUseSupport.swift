// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Personal build: which mixer rows are likely wanted now. The app in front
/// leads, then the ones sounding, then the rest, each by how much it is used.
struct MixerAppPriority: Equatable {
    var front: String?
    var playing: Set<String> = []
    var scores: [String: Double] = [:]

    private func tier(_ id: String?) -> Int {
        guard let id else { return 2 }
        return id == front ? 0 : playing.contains(id) ? 1 : 2
    }

    /// Whether the first goes ahead of the second; nil when nothing sets them apart.
    func precedes(_ lhs: String?, _ rhs: String?) -> Bool? {
        let left = tier(lhs), right = tier(rhs)
        if left != right { return left < right }
        let leftScore = lhs.flatMap { scores[$0] } ?? 0, rightScore = rhs.flatMap { scores[$0] } ?? 0
        return leftScore == rightScore ? nil : leftScore > rightScore
    }
}

/// How much each app is used: the minutes it spends in front or sounding,
/// halved every three days, so the order follows a new habit within days.
struct MixerUseScores: Equatable {
    static let halfLife: TimeInterval = 3 * 24 * 60 * 60
    /// The longest stretch counted at once: a Mac left alone with an app in
    /// front is not a whole afternoon of use.
    static let longestStretch: TimeInterval = 2 * 60 * 60
    static let shortestStretch: TimeInterval = 3
    static let maximumCount = 60

    /// App identity → minutes and when they were counted, as stored.
    private(set) var entries: [String: [Double]]

    init(_ stored: [String: [Double]] = [:]) {
        entries = stored.filter { $0.value.count == 2 && $0.value.allSatisfy(\.isFinite) }
    }

    /// False when the stretch is too short to say anything, as an app only passed by.
    @discardableResult
    mutating func credit(_ id: String, seconds: TimeInterval, now: Date) -> Bool {
        guard !id.isEmpty, seconds >= Self.shortestStretch else { return false }
        let time = now.timeIntervalSinceReferenceDate
        entries[id] = [score(id, now: now) + min(seconds, Self.longestStretch) / 60, time]
        if entries.count > Self.maximumCount {
            let current = scores(now: now)
            if let least = current.min(by: { $0.value < $1.value })?.key { entries[least] = nil }
        }
        return true
    }

    func score(_ id: String, now: Date) -> Double {
        guard let entry = entries[id] else { return 0 }
        return entry[0] * pow(0.5, max(0, now.timeIntervalSinceReferenceDate - entry[1]) / Self.halfLife)
    }

    func scores(now: Date) -> [String: Double] {
        Dictionary(uniqueKeysWithValues: entries.keys.map { ($0, score($0, now: now)) })
    }
}
