// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Takes AirDrop from "Everyone" back to "Contacts Only" after a quarter hour
/// without use, so a mode chosen for one transfer does not stay for days. It
/// never switches AirDrop off: the iPhone would then stop finding this Mac.
///
/// Islet's own utility. Nothing runs while it is off. While on, one check a
/// minute reads sharingd's saved mode and the Downloads folder's date; the
/// change saves the mode and restarts sharingd, which reads it only as it
/// starts (launchd brings it straight back).
final class AirDropAutoOffService {
    static let shared = AirDropAutoOffService()

    private static let domain = "com.apple.sharingd" as CFString
    private static let modeKey = "DiscoverableMode" as CFString

    private var timer: Timer?
    private var activeSince: Date?
    private var downloadsDate: Date?

    private init() {}

    static var isEnabled: Bool {
        NotchHomeSupport.isEnabled && UserDefaults.standard.bool(forKey: DefaultsKey.airDropAutoOff)
    }

    func syncWithPreferences() {
        if Self.isEnabled { start() } else { stop() }
    }

    private func start() {
        guard timer == nil else { return }
        activeSince = nil
        downloadsDate = Self.downloadsModified()
        check()
        let timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in self?.check() }
        timer.tolerance = 15
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        activeSince = nil
        downloadsDate = nil
    }

    private func check(now: Date = Date()) {
        guard AirDropAutoOffSupport.isOpenToEveryone(Self.currentMode()) else {
            activeSince = nil
            return
        }
        let downloads = Self.downloadsModified()
        let changed = downloads != nil && downloads != downloadsDate
        downloadsDate = downloads
        let since = AirDropAutoOffSupport.activeSince(previous: activeSince, downloadsChanged: changed, now: now)
        activeSince = since
        guard AirDropAutoOffSupport.shouldNarrow(activeSince: since, now: now) else { return }
        activeSince = nil
        returnToContacts()
    }

    private static func currentMode() -> String? {
        CFPreferencesAppSynchronize(domain)
        return CFPreferencesCopyAppValue(modeKey, domain) as? String
    }

    /// The folder's own date only: its listing stays unread.
    private static func downloadsModified() -> Date? {
        guard let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first else {
            return nil
        }
        return try? folder.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }

    private func returnToContacts() {
        CFPreferencesSetAppValue(Self.modeKey, AirDropAutoOffSupport.contactsMode as CFString, Self.domain)
        CFPreferencesAppSynchronize(Self.domain)
        DispatchQueue.global(qos: .utility).async {
            _ = BoundedProcessRunner.run("/usr/bin/killall", ["sharingd"], timeout: 5, maxOutputBytes: 4096)
        }
        let strings = AirDropAutoOffStrings.localized(L10n.shared.language)
        // In the island, since macOS may be keeping Islet's notifications silent.
        guard !NotchService.shared.showIsletNotice(strings.notice, symbol: "person.2.fill") else { return }
        Notifier.post(title: strings.notificationTitle, body: strings.notificationBody)
    }
}
