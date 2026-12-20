// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The battery detail's last day, read from `pmset -g log`, and the extra
/// values it reads from AppleSmartBattery.
enum BatteryHistoryTests {
    static func run(_ suite: TestSuite) {
        let log = """
        2026-12-13 18:38:28 +0100 DarkWake            \tDarkWake from Deep Idle [CDNP] : due to rtc/SleepService Using BATT (Charge:45%) 2 secs
        2026-12-13 18:38:30 +0100 Assertions          \tSummary- [System: PrevIdle] Using Batt(Charge: 44)
        2026-12-13 18:38:31 +0100 Sleep               \tEntering Sleep state due to 'Sleep Service Back to Sleep':TCPKeepAlive=active Using Batt (Charge:44%) 1025 secs
        2026-12-16 06:20:36 +0100 Assertions          \tSummary- [System: PrevIdle DeclUser kCPU kDisp] Using Batt(
        2026-12-20 16:05:25 +0100 Assertions          \tSummary- [System: PrevIdle DeclUser SRPrevSleep kCPU kDisp] Using AC(Charge: 80)
        2026-12-20 16:10:00 +0100 Wake                \tWake from Normal Sleep [CDNVA] : due to UserActivity Using AC (Charge:81%) 3 secs
        2026-12-20 16:20:00 +0100 Notification        \tDisplay is turned on
        2026-12-20 18:08:56 +0100 Assertions          \tSummary- [System: PrevIdle DeclUser IntPrevDisp kDisp] Using Batt(Charge: 79)
        """
        let points = BatteryHistorySupport.parse(log)
        suite.expect(points.count == 6, "the power log yields one reading per line that names a charge")
        suite.expect(points.map(\.percent) == [45, 44, 44, 80, 81, 79], "each reading keeps its charge")
        suite.expect(points.map(\.onPower) == [false, false, false, true, true, false],
                     "AC, Batt and BATT tell the adapter from the battery")
        suite.expect(BatteryHistorySupport.point(in: "2026-12-16 06:20:36 +0100 Assertions Using Batt(") == nil,
                     "a source without a charge is left out")
        suite.expect(BatteryHistorySupport.point(in: "Using AC(Charge: 80)") == nil,
                     "a line without its date is left out")
        suite.expect(BatteryHistorySupport.point(in: "2026-12-20 16:05:25 +0100 Assertions Using AC(Charge: 180)") == nil,
                     "a charge past 100 is left out")
        let first = points.first?.date.timeIntervalSince1970
        suite.expect(first == 1_797_183_508, "the log's dates keep their offset from UTC")

        let now = points[points.count - 1].date.addingTimeInterval(600)
        let day = BatteryHistorySupport.lastDay(points, now: now)
        suite.expect(day.count == 4, "the last day keeps its readings and one before it")
        suite.expect(day.first?.date == now.addingTimeInterval(-BatteryHistorySupport.window)
                        && day.first?.percent == 44 && day.first?.onPower == false,
                     "the reading before the day starts the line at the window's edge")
        let current = BatteryHistoryPoint(date: now, percent: 78, onPower: false)
        suite.expect(BatteryHistorySupport.lastDay(points, now: now, current: current).last == current,
                     "the charge now closes the line")
        suite.expect(BatteryHistorySupport.lastSwitch(day) == points[5].date,
                     "the last switch is the first reading on the battery after the adapter")
        suite.expect(BatteryHistorySupport.lastSwitch(Array(day.prefix(1))) == nil,
                     "a day on one source has no switch")
        let spans = BatteryHistorySupport.powerSpans(day, now: now)
        suite.expect(spans.count == 1, "one stretch on the adapter is one shaded span")
        if let span = spans.first {
            let start = now.addingTimeInterval(-BatteryHistorySupport.window)
            suite.expect(abs(span.lowerBound - BatteryHistorySupport.fraction(points[3].date, start: start)) < 1e-9
                            && abs(span.upperBound - BatteryHistorySupport.fraction(points[5].date, start: start)) < 1e-9,
                         "the span runs from plugging in to unplugging")
        }
        let plugged = day + [BatteryHistoryPoint(date: now.addingTimeInterval(-300), percent: 79, onPower: true)]
        suite.expect(BatteryHistorySupport.powerSpans(plugged, now: now).last?.upperBound == 1,
                     "a Mac still on its adapter shades the span to now")

        let details = BatteryDetails.details(from: [
            "AvgTimeToFull": 45, "FullyCharged": false,
            "BatteryData": ["NominalChargeCapacity": 5434, "AppleRawMaxCapacity": 5290, "DesignCapacity": 5760],
            "DesignCycleCount9C": 1000,
        ])
        suite.expect(details.capacity == 5434 && details.designCapacity == 5760,
                     "the capacity is the one the battery's health is figured from")
        suite.expect(details.designCycles == 1000, "the cycles the battery is made for are read")
        suite.expect(details.timeToFullMinutes == 45, "the time to full is read while charging")
        suite.expect(BatteryDetails.details(from: ["AvgTimeToFull": 65535]).timeToFullMinutes == nil,
                     "65535 means no time to full")
        suite.expect(BatteryDetails.details(from: ["AppleRawMaxCapacity": 5290]).capacity == 5290,
                     "the raw capacity stands in when the smoothed one is missing")
    }
}
