// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Combine

/// Personal build: watches which app is in front and which ones sound, from
/// the notices the system and the mixer already send, and keeps the order the
/// mixer's lists show. An open list holds its order while apps start and stop
/// sounding, so no row moves away from under the pointer; it only changes
/// there when another app comes to the front or the list itself changes.
final class MixerUseTracker: ObservableObject {
    static let shared = MixerUseTracker()
    private static let storageKey = "personalMixerUse"
    /// Scores reach the disk this often, and on quit: every write to the
    /// preferences wakes whatever watches them.
    private static let saveInterval: TimeInterval = 10 * 60

    @Published private(set) var priority = MixerAppPriority()

    private var scores = MixerUseScores()
    private var front: (id: String, since: Date)?
    private var playing: [String: Date] = [:]
    private var listed: Set<String> = []
    private var openLists = 0
    private var observers: [NSObjectProtocol] = []
    private var subscription: AnyCancellable?
    private var lastSave = Date.distantPast

    static var isEnabled: Bool {
        NotchHomeSupport.isEnabled && AppFeature.mixer.isAvailable
            && UserDefaults.standard.bool(forKey: DefaultsKey.mixerSortsByUse)
    }

    func syncWithPreferences() {
        Self.isEnabled ? start() : stop()
    }

    private func start() {
        guard subscription == nil else { return }
        scores = MixerUseScores(UserDefaults.standard.dictionary(forKey: Self.storageKey) as? [String: [Double]] ?? [:])
        lastSave = Date()
        let center = NSWorkspace.shared.notificationCenter
        observers = [center.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
                                        object: nil, queue: .main) { [weak self] note in
            self?.frontChanged(note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
        }, center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.settle()
        }, center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.restart()
        }]
        subscription = AppVolumeMixer.shared.$apps.sink { [weak self] apps in self?.appsChanged(apps) }
        frontChanged(NSWorkspace.shared.frontmostApplication)
    }

    func stop() {
        guard subscription != nil else { return }
        settle()
        save()
        subscription = nil
        observers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        observers = []
        front = nil
        playing = [:]
        listed = []
    }

    // MARK: Lists

    func listAppeared() {
        openLists += 1
        if openLists == 1 { refresh() }
    }

    func listDisappeared() {
        openLists = max(0, openLists - 1)
        if openLists == 0 { refresh() }
    }

    private func refresh() {
        guard subscription != nil else { return }
        let next = MixerAppPriority(front: front?.id, playing: Set(playing.keys), scores: scores.scores(now: Date()))
        if next != priority { priority = next }
    }

    // MARK: Use

    /// Islet's own windows are where the mixer is opened from, so the app
    /// that was in front before them stays the one in front.
    private func frontChanged(_ app: NSRunningApplication?) {
        guard let app, let id = app.bundleIdentifier, app.activationPolicy == .regular,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier, id != front?.id else { return }
        let now = Date()
        if let front { credit(front.id, since: front.since, now: now) }
        front = (id, now)
        refresh()
    }

    private func appsChanged(_ apps: [MixerApp]) {
        let now = Date()
        let sounding = Set(apps.filter(\.isPlaying).compactMap(\.persistenceID))
        for (id, since) in playing where !sounding.contains(id) {
            credit(id, since: since, now: now)
            playing[id] = nil
        }
        for id in sounding where playing[id] == nil { playing[id] = now }
        let ids = Set(apps.compactMap(\.persistenceID))
        let changed = ids != listed
        listed = ids
        if openLists == 0 || changed { refresh() }
    }

    private func credit(_ id: String, since: Date, now: Date) {
        guard scores.credit(id, seconds: now.timeIntervalSince(since), now: now),
              now.timeIntervalSince(lastSave) >= Self.saveInterval else { return }
        save()
    }

    /// Counts what is still going on and starts it over from now.
    private func settle() {
        let now = Date()
        if let front {
            scores.credit(front.id, seconds: now.timeIntervalSince(front.since), now: now)
            self.front = (front.id, now)
        }
        for (id, since) in playing {
            scores.credit(id, seconds: now.timeIntervalSince(since), now: now)
            playing[id] = now
        }
    }

    /// The hours asleep are not use.
    private func restart() {
        let now = Date()
        if let front { self.front = (front.id, now) }
        for id in playing.keys { playing[id] = now }
    }

    private func save() {
        lastSave = Date()
        UserDefaults.standard.set(scores.entries, forKey: Self.storageKey)
    }
}
