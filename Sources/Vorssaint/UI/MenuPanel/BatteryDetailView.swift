// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Personal build: the battery's detail at a glance. The charge and what it
/// means in time, the charge over the last day with the hours on the
/// adapter shaded, then the battery's health, cycles, temperature and draw.
struct BatteryDetailView: View {
    static var isShown: Bool { NotchHomeSupport.isEnabled && PowerSampler.hasInternalBattery }

    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var monitor = SystemMonitor.shared
    @ObservedObject private var history = BatteryHistoryStore.shared
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(DefaultsKey.temperatureUnit) private var temperatureUnit = TemperatureUnit.celsius.rawValue
    @State private var details = BatteryDetails()
    @State private var detailsRead = Date.distantPast

    private var text: IsletInfoStrings { IsletInfoStrings.localized(l10n.language) }
    private var locale: Locale { l10n.language.formattingLocale() }
    private var power: PowerReading? { monitor.snapshot.power }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            hero.panelCard()
            chartCard.panelCard()
            tiles
            if !monitor.snapshot.peripheralBatteries.isEmpty { peripherals.panelCard() }
        }
        .environment(\.locale, locale)
        .onAppear {
            history.refresh()
            readDetails(force: true)
        }
        // The store reads the log again at most every five minutes.
        .onReceive(monitor.$snapshot) { _ in
            history.refresh()
            readDetails(force: false)
        }
    }

    /// The registry's extra values change slowly; a read every ten seconds keeps
    /// the time to full current without one at every sample.
    private func readDetails(force: Bool) {
        guard force || Date().timeIntervalSince(detailsRead) >= 10 else { return }
        detailsRead = Date()
        if let read = BatteryDetails.read() { details = read }
    }

    // MARK: Charge

    private var charge: Int? { power?.chargePercent }
    private var onPower: Bool { power?.externalConnected ?? false }
    private var charging: Bool { power?.isCharging ?? false }

    private var tint: Color {
        if onPower { return PanelMetricColor.green(for: colorScheme) }
        guard let charge else { return .primary }
        if charge <= 10 { return PanelMetricColor.red(for: colorScheme) }
        if charge <= 20 { return PanelMetricColor.yellow(for: colorScheme) }
        return PanelMetricColor.green(for: colorScheme)
    }

    private var hero: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(charge.map { "\($0)%" } ?? "–")
                    .font(.system(size: 30, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(stateLine)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.8))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if let switchLine {
                    Text(switchLine)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            BatteryGlyph(level: Double(charge ?? 0) / 100, tint: tint, onPower: onPower)
                .frame(width: 62, height: 30)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    /// What the charge means now: time left on battery, time to full while
    /// charging, or that the adapter is holding it.
    private var stateLine: String {
        guard let power else { return l10n.s.powerUnavailable }
        if charging {
            if let minutes = details.timeToFullMinutes {
                return "\(text.charging) · " + String(format: text.fullInFormat, duration(Double(minutes) * 60))
            }
            return text.charging
        }
        if power.externalConnected {
            return details.fullyCharged || charge == 100
                ? "\(l10n.s.powerPluggedIn) · \(text.fullyCharged)" : "\(l10n.s.powerPluggedIn) · \(text.idle)"
        }
        if let seconds = power.timeRemainingSeconds {
            return "\(l10n.s.powerOnBattery) · " + String(format: text.remainingFormat, duration(seconds))
        }
        return l10n.s.powerOnBattery
    }

    /// How long ago the Mac came off its adapter, or went on it.
    private var switchLine: String? {
        guard let date = BatteryHistorySupport.lastSwitch(chartPoints) else { return nil }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.unitsStyle = .short
        let ago = formatter.localizedString(for: date, relativeTo: Date())
        return String(format: onPower ? text.pluggedFormat : text.unpluggedFormat, ago)
    }

    private func duration(_ seconds: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        var calendar = Calendar.current
        calendar.locale = locale
        formatter.calendar = calendar
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = seconds >= 3600 ? [.hour, .minute] : [.minute]
        formatter.zeroFormattingBehavior = .dropAll
        return formatter.string(from: max(60, seconds)) ?? ""
    }

    // MARK: Last day

    /// The log's readings and the charge now, which the log may not have yet.
    private var chartPoints: [BatteryHistoryPoint] {
        var points = history.points
        if let charge { points.append(BatteryHistoryPoint(date: Date(), percent: charge, onPower: onPower)) }
        return points
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(text.lastDay)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2).fill(PanelMetricColor.green(for: colorScheme).opacity(0.3))
                        .frame(width: 10, height: 8)
                    Text(l10n.s.powerPluggedIn)
                }
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)
            }
            if history.loaded, chartPoints.count >= 2 {
                BatteryHistoryChart(points: chartPoints, now: Date(),
                                    tint: PanelMetricColor.green(for: colorScheme),
                                    powerTint: PanelMetricColor.green(for: colorScheme))
                    .frame(height: 70)
                HStack {
                    Text(String(format: text.hoursAgoFormat, 24))
                    Spacer()
                    Text(String(format: text.hoursAgoFormat, 12))
                    Spacer()
                    Text(text.now)
                }
                .font(.system(size: 9))
                .foregroundStyle(.tertiary)
            } else {
                Group {
                    if history.loaded { Text(text.noHistory) } else { ProgressView().controlSize(.small) }
                }
                .font(.system(size: 10.5))
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, minHeight: 70)
            }
        }
    }

    // MARK: Tiles

    private var tiles: some View {
        let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
            tile(text.health, symbol: "heart.fill", tint: PanelMetricColor.pink(for: colorScheme),
                 value: power?.healthPercent.map { "\(Int($0.rounded()))%" } ?? "–",
                 caption: capacityCaption)
            tile(text.cycles, symbol: "arrow.triangle.2.circlepath", tint: .accentColor,
                 value: power?.cycleCount.map { $0.formatted(.number.locale(locale)) } ?? "–",
                 caption: details.designCycles.map { String(format: text.cyclesOfFormat, $0.formatted(.number.locale(locale))) })
            tile(text.temperature, symbol: "thermometer.medium", tint: PanelMetricColor.orange(for: colorScheme),
                 value: monitor.snapshot.batteryTemperature.map {
                     MetricFormat.temperature($0, unit: TemperatureUnit(rawValue: temperatureUnit) ?? .celsius)
                 } ?? "–",
                 caption: nil)
            tile(text.power, symbol: "bolt.fill", tint: PanelMetricColor.yellow(for: colorScheme),
                 value: power?.batteryWatts.map { MetricFormat.watts(abs($0)) } ?? "–",
                 caption: powerCaption)
        }
    }

    private var capacityCaption: String? {
        guard let capacity = details.capacity, let design = details.designCapacity else { return nil }
        return String(format: text.capacityFormat, capacity.formatted(.number.locale(locale)),
                      design.formatted(.number.locale(locale)))
    }

    private var powerCaption: String? {
        guard let power else { return nil }
        if let flow = power.batteryWatts, abs(flow) >= 0.05 {
            return flow > 0 ? text.charging : text.discharging
        }
        if power.externalConnected, let rated = power.adapterMaxWatts {
            return String(format: text.adapterFormat, MetricFormat.watts(rated))
        }
        return power.externalConnected ? text.idle : nil
    }

    private func tile(_ title: String, symbol: String, tint: Color, value: String, caption: String?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol).foregroundStyle(tint)
            }
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            Text(value)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
            Text(caption ?? " ")
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelCard()
        .accessibilityElement(children: .combine)
    }

    // MARK: Devices

    private var peripherals: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(text.peripherals)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)
            ForEach(PeripheralBatterySupport.sorted(monitor.snapshot.peripheralBatteries).prefix(5)) { device in
                HStack(spacing: 8) {
                    Text(device.name)
                        .font(.system(size: 11))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 8)
                    UsageBar(fraction: Double(device.percent) / 100,
                             tint: device.percent <= 20 ? PanelMetricColor.red(for: colorScheme)
                                : PanelMetricColor.green(for: colorScheme))
                        .frame(width: 60)
                    Text("\(device.percent)%")
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .frame(width: 34, alignment: .trailing)
                }
            }
        }
    }
}

/// A battery drawn to its charge, with a bolt while on the adapter.
private struct BatteryGlyph: View {
    let level: Double
    let tint: Color
    let onPower: Bool

    var body: some View {
        GeometryReader { proxy in
            let nub: CGFloat = 4
            let body = CGSize(width: proxy.size.width - nub - 1, height: proxy.size.height)
            HStack(spacing: 1) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(.primary.opacity(0.35), lineWidth: 1.5)
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(tint)
                        .frame(width: max(4, (body.width - 6) * min(1, max(0, level))))
                        .padding(3)
                    if onPower {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.4), radius: 1)
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(width: body.width, height: body.height)
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(.primary.opacity(0.35))
                    .frame(width: nub, height: body.height * 0.36)
            }
        }
    }
}

/// The charge over the last day: a line over its area, the hours on the
/// adapter shaded behind it, guides at half and full.
private struct BatteryHistoryChart: View {
    let points: [BatteryHistoryPoint]
    let now: Date
    let tint: Color
    let powerTint: Color

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let start = now.addingTimeInterval(-BatteryHistorySupport.window)
            let location = { (point: BatteryHistoryPoint) -> CGPoint in
                CGPoint(x: size.width * BatteryHistorySupport.fraction(point.date, start: start),
                        y: size.height * (1 - Double(point.percent) / 100))
            }
            ZStack(alignment: .topLeading) {
                ForEach(Array(BatteryHistorySupport.powerSpans(points, now: now).enumerated()), id: \.offset) { _, span in
                    Rectangle()
                        .fill(powerTint.opacity(0.16))
                        .frame(width: max(1, size.width * (span.upperBound - span.lowerBound)), height: size.height)
                        .offset(x: size.width * span.lowerBound)
                }
                ForEach([0.0, 0.5, 1.0], id: \.self) { level in
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: size.height * level))
                        path.addLine(to: CGPoint(x: size.width, y: size.height * level))
                    }
                    .stroke(.primary.opacity(level == 1 ? 0.2 : 0.1),
                            style: StrokeStyle(lineWidth: 0.5, dash: level == 1 ? [] : [3, 3]))
                }
                Path { path in
                    guard let first = points.first else { return }
                    path.move(to: CGPoint(x: location(first).x, y: size.height))
                    for point in points { path.addLine(to: location(point)) }
                    path.addLine(to: CGPoint(x: location(points[points.count - 1]).x, y: size.height))
                    path.closeSubpath()
                }
                .fill(LinearGradient(colors: [tint.opacity(0.32), tint.opacity(0.04)],
                                     startPoint: .top, endPoint: .bottom))
                Path { path in
                    guard let first = points.first else { return }
                    path.move(to: location(first))
                    for point in points.dropFirst() { path.addLine(to: location(point)) }
                }
                .stroke(tint, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                if let last = points.last {
                    Circle().fill(tint).frame(width: 6, height: 6)
                        .position(location(last))
                }
                ForEach([(1.0, "100%"), (0.5, "50%")], id: \.0) { level, label in
                    Text(verbatim: label)
                        .font(.system(size: 8))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 2)
                        .position(x: 14, y: size.height * (1 - level) + 6)
                }
            }
        }
    }
}
