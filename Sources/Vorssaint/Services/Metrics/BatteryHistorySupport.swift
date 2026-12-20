// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation
import IOKit

/// One reading of the charge from the power log: when, how full, and whether
/// the Mac was on its adapter then.
struct BatteryHistoryPoint: Equatable, Sendable {
    let date: Date
    let percent: Int
    let onPower: Bool
}

/// The charge over the last day, read from the power log macOS keeps
/// (`pmset -g log`), which notes the charge at every sleep, wake and change of
/// what keeps the Mac awake: a few hundred readings a day, back a week.
enum BatteryHistorySupport {
    static let window: TimeInterval = 24 * 3600

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        return formatter
    }()

    /// Reads lines such as
    /// `2026-12-20 16:05:25 +0100 Assertions  Summary- [...] Using AC(Charge: 80)` and
    /// `2026-12-13 18:38:30 +0100 Sleep  Entering Sleep state [...] Using Batt (Charge:45%) 1025 secs`.
    /// A line naming the source without a charge is left out.
    static func parse(_ log: String) -> [BatteryHistoryPoint] {
        var points: [BatteryHistoryPoint] = []
        log.enumerateLines { line, _ in
            guard let point = point(in: line) else { return }
            points.append(point)
        }
        return points.sorted { $0.date < $1.date }
    }

    static func point(in line: String) -> BatteryHistoryPoint? {
        guard let using = line.range(of: "Using ") else { return nil }
        let rest = line[using.upperBound...]
        let onPower: Bool
        if rest.hasPrefix("AC") {
            onPower = true
        } else if rest.prefix(4).lowercased() == "batt" {
            onPower = false
        } else {
            return nil
        }
        // The charge follows the source at once: "AC(Charge: 80)", "BATT (Charge:45%)".
        guard let charge = rest.prefix(16).range(of: "Charge:") else { return nil }
        let digits = rest[charge.upperBound...].drop(while: { $0 == " " }).prefix(while: \.isNumber)
        guard let percent = Int(digits), (0...100).contains(percent), line.count >= 25,
              let date = dateFormatter.date(from: String(line.prefix(25))) else { return nil }
        return BatteryHistoryPoint(date: date, percent: percent, onPower: onPower)
    }

    /// The readings of the last day, led by the last one before it so the
    /// line starts at the window's edge, and closed by the charge now.
    static func lastDay(_ points: [BatteryHistoryPoint], now: Date,
                        current: BatteryHistoryPoint? = nil) -> [BatteryHistoryPoint] {
        let start = now.addingTimeInterval(-window)
        var result = points.filter { $0.date >= start && $0.date <= now }
        if let before = points.last(where: { $0.date < start }) {
            result.insert(BatteryHistoryPoint(date: start, percent: before.percent, onPower: before.onPower), at: 0)
        }
        if let current { result.append(current) }
        return result
    }

    /// When the Mac last went onto its adapter or off it, or nil when the
    /// readings never change source.
    static func lastSwitch(_ points: [BatteryHistoryPoint]) -> Date? {
        guard let last = points.last else { return nil }
        var index = points.count - 1
        while index > 0, points[index - 1].onPower == last.onPower { index -= 1 }
        return index > 0 ? points[index].date : nil
    }

    /// The spans of the window spent on the adapter, as fractions of it.
    static func powerSpans(_ points: [BatteryHistoryPoint], now: Date) -> [ClosedRange<Double>] {
        let start = now.addingTimeInterval(-window)
        var spans: [ClosedRange<Double>] = []
        var open: Date?
        for point in points {
            if point.onPower, open == nil { open = point.date }
            if !point.onPower, let from = open {
                spans.append(fraction(from, start: start)...fraction(point.date, start: start))
                open = nil
            }
        }
        if let from = open { spans.append(fraction(from, start: start)...1) }
        return spans.filter { $0.upperBound > $0.lowerBound }
    }

    static func fraction(_ date: Date, start: Date) -> Double {
        min(1, max(0, date.timeIntervalSince(start) / window))
    }
}

/// What AppleSmartBattery tells beyond the sampler's reading: the capacity in
/// mAh against the design's, the cycles it is made for, and the time to a
/// full charge.
struct BatteryDetails: Equatable {
    var capacity: Int?
    var designCapacity: Int?
    var designCycles: Int?
    var timeToFullMinutes: Int?
    var fullyCharged = false

    static func read() -> BatteryDetails? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var unmanaged: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &unmanaged, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let props = unmanaged?.takeRetainedValue() as? [String: Any] else { return nil }
        return details(from: props)
    }

    static func details(from props: [String: Any]) -> BatteryDetails {
        func int(_ key: String) -> Int? {
            if let value = props[key] as? NSNumber { return value.intValue }
            return (props["BatteryData"] as? [String: Any])?[key].flatMap { ($0 as? NSNumber)?.intValue }
        }
        var details = BatteryDetails()
        // The same capacity the battery's health is figured from.
        details.capacity = [int("NominalChargeCapacity"), int("FullChargeCapacity"), int("AppleRawMaxCapacity")]
            .compactMap { $0 }.first { $0 > 0 }
        details.designCapacity = int("DesignCapacity").flatMap { $0 > 0 ? $0 : nil }
        details.designCycles = int("DesignCycleCount9C").flatMap { $0 > 0 ? $0 : nil }
        // 65535 stands for "not charging" or "still working it out".
        details.timeToFullMinutes = int("AvgTimeToFull").flatMap { (1..<65535).contains($0) ? $0 : nil }
        details.fullyCharged = (props["FullyCharged"] as? Bool) ?? false
        return details
    }
}

/// Reads the power log off the main thread, at most every five minutes while
/// the battery detail shows.
final class BatteryHistoryStore: ObservableObject {
    static let shared = BatteryHistoryStore()
    @Published private(set) var points: [BatteryHistoryPoint] = []
    @Published private(set) var loaded = false
    private var reading = false
    private var lastRead = Date.distantPast

    func refresh() {
        guard !reading, !loaded || Date().timeIntervalSince(lastRead) >= 300 else { return }
        reading = true
        DispatchQueue.global(qos: .utility).async {
            let result = BoundedProcessRunner.run("/usr/bin/pmset", ["-g", "log"],
                                                  timeout: 20, maxOutputBytes: 64 << 20)
            let points = result.timedOut || result.status != 0
                ? [] : BatteryHistorySupport.parse(String(decoding: result.output, as: UTF8.self))
            let recent = BatteryHistorySupport.lastDay(points, now: Date())
            DispatchQueue.main.async {
                self.points = recent
                self.loaded = true
                self.reading = false
                self.lastRead = Date()
            }
        }
    }
}
