// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Personal build: the Calendar page in less room. Each appointment is one
/// short row, its times in a column, its title over where it is, and how
/// soon it starts or how long it has left; the week strip names its month
/// and year at its start.
enum NotchCalendarCompact {
    static let accent = Color(red: 1, green: 0.36, blue: 0.39)

    /// "Today", "Tomorrow" or the day after, in the language's own word, from
    /// the system's relative dates; nil for any other day.
    static func relativeDay(_ day: Date, locale: Locale) -> String? {
        let relative = DateFormatter()
        relative.locale = locale
        relative.dateStyle = .medium
        relative.timeStyle = .none
        relative.doesRelativeDateFormatting = true
        let plain = DateFormatter()
        plain.locale = locale
        plain.dateStyle = .medium
        plain.timeStyle = .none
        let word = relative.string(from: day)
        guard word != plain.string(from: day), let first = word.first else { return nil }
        return String(first).uppercased(with: locale) + word.dropFirst()
    }

    /// "40 min" or "1 h 20 min", as the language abbreviates them.
    static func duration(_ seconds: TimeInterval, locale: Locale) -> String {
        let formatter = DateComponentsFormatter()
        var calendar = Calendar.current
        calendar.locale = locale
        formatter.calendar = calendar
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = seconds >= 3600 ? [.hour, .minute] : [.minute]
        formatter.zeroFormattingBehavior = .dropAll
        return formatter.string(from: max(60, (seconds / 60).rounded(.up) * 60)) ?? ""
    }

    /// The month's name with its first letter raised, as Calendar heads it.
    static func monthTitle(_ date: Date, locale: Locale) -> String {
        let title = date.formatted(.dateTime.month(.wide).year().locale(locale))
        guard let first = title.first else { return title }
        return String(first).uppercased(with: locale) + title.dropFirst()
    }
}

/// The day an agenda group belongs to: "Today · Sun 20 Dec".
struct NotchCalendarCompactDayLabel: View {
    let day: Date
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 5) {
            if let word = NotchCalendarCompact.relativeDay(day, locale: locale) {
                Text(word).foregroundStyle(.white.opacity(0.9))
                Text(verbatim: "·")
            }
            Text(day, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
        }
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(.white.opacity(0.5))
        .lineLimit(1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// One appointment in a row about 34 points tall.
struct NotchCalendarCompactRow: View {
    let event: NotchCalendarEvent
    let day: Date
    let now: Date
    let isNext: Bool
    let text: NotchCalendarStrings
    /// Whether the event counts down on its own; nil when it cannot.
    let countdown: Bool?
    let joins: Bool
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.locale) private var locale
    @Environment(\.colorSchemeContrast) private var contrast

    static let timeWidth: CGFloat = 40

    private var info: IsletInfoStrings { IsletInfoStrings.localized(l10n.language) }
    private var ongoing: Bool { !event.allDay && event.start <= now && event.end > now }
    private var ended: Bool { event.end <= now }
    private var startsHere: Bool { Calendar.current.isDate(event.start, inSameDayAs: day) }
    private var endsHere: Bool { Calendar.current.isDate(event.end.addingTimeInterval(-1), inSameDayAs: day) }

    var body: some View {
        HStack(spacing: 8) {
            times
                .frame(width: Self.timeWidth, alignment: .leading)
            RoundedRectangle(cornerRadius: 1.5)
                .fill(event.color.color)
                .frame(width: 3)
                .padding(.vertical, 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(event.title.isEmpty ? text.untitled : event.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                if let place {
                    HStack(spacing: 4) {
                        if joins { Image(systemName: "video.fill").accessibilityLabel(text.joinMeeting) }
                        if countdown == true { Image(systemName: "timer").accessibilityLabel(text.countdown) }
                        Text(place).lineLimit(1).truncationMode(.tail)
                    }
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.55))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let badge {
                Text(badge)
                    .font(.system(size: 10, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(ongoing ? Color.mint : .white.opacity(isNext ? 0.9 : 0.6))
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .padding(.vertical, 5)
        .padding(.leading, 9)
        .padding(.trailing, 10)
        .frame(minHeight: 34)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(event.color.color.opacity(ongoing ? 0.22 : 0.1),
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(.white.opacity(contrast == .increased ? 0.5 : ongoing ? 0.18 : isNext ? 0.1 : 0.04),
                              lineWidth: 0.75)
        }
        .opacity(ended ? 0.5 : 1)
    }

    /// Where the event is, or the calendar it belongs to, with marks for a
    /// meeting link and a countdown chosen for it.
    private var place: String? {
        let location = event.location.trimmingCharacters(in: .whitespacesAndNewlines)
        let line = location.isEmpty ? event.calendar : location
        return line.isEmpty && !joins && countdown != true ? nil : line
    }

    @ViewBuilder private var times: some View {
        if event.allDay || (!startsHere && !endsHere) {
            Text(text.allDay)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(alignment: .leading, spacing: 1) {
                Group {
                    if startsHere { Text(event.start, format: .dateTime.hour().minute()) } else { Text(verbatim: "—") }
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                Group {
                    if endsHere { Text(event.end, format: .dateTime.hour().minute()) } else { Text(verbatim: "—") }
                }
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.5))
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
    }

    /// How long an event under way has left, or how soon one later today starts.
    private var badge: String? {
        if ongoing {
            return String(format: info.leftFormat, NotchCalendarCompact.duration(event.end.timeIntervalSince(now), locale: locale))
        }
        guard !event.allDay, event.start > now, Calendar.current.isDate(event.start, inSameDayAs: now) else { return nil }
        return String(format: info.inFormat, NotchCalendarCompact.duration(event.start.timeIntervalSince(now), locale: locale))
    }
}

/// The week strip's start: the month and year the week is in. It opens the
/// month grid, as the title in the island's row does where it fits.
struct NotchCalendarStripMonth: View {
    let focus: Date
    let title: String
    let action: () -> Void
    @Environment(\.locale) private var locale

    static let width: CGFloat = 40

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(focus.formatted(.dateTime.month(.abbreviated).locale(locale))
                        .trimmingCharacters(in: CharacterSet(charactersIn: ".")).uppercased(with: locale))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(NotchCalendarCompact.accent)
                Text(focus, format: .dateTime.year())
                    .font(.system(size: 10, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.6))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: Self.width)
            .frame(maxHeight: .infinity)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(NotchButtonStyle(cornerRadius: 10, lifts: false))
        .help(title)
        .accessibilityLabel(Text(focus, format: .dateTime.month(.wide).year()))
        .accessibilityHint(title)
    }
}
