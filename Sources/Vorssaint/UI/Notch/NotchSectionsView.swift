// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// An in-place destination gallery. It only observes navigation, never the
/// contents or services of the sections represented by its buttons.
///
/// Rows step in whole, so the grid always rests on a row boundary; a dot per
/// resting position shows where it is and that more rows follow. Rows that
/// have stepped away keep their place for the motion but take no clicks.
struct NotchSectionsView: View {
    @ObservedObject var service: NotchService
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var normalMode = InputDefaultsMode.shared
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var text: NotchStrings { FeatureStrings.notch(l10n.language) }
    private var sections: [NotchModule] { service.filteredSections }
    private var panelTiles: [NotchExploreExtra] { service.filteredPanelTiles }
    private var tileCount: Int { sections.count + panelTiles.count }
    /// The personal build orders every tile by use; upstream keeps pages first.
    private var tiles: [NotchExploreTile] { service.exploreTiles }
    private static let pitch = NotchLayout.sectionTileHeight + NotchLayout.sectionSpacing
    @State private var galleryWidth: CGFloat = 0

    var body: some View {
        // The gallery stays mounted under the empty state. Swapping one for
        // the other rebuilt the island's top row, and the search field in it
        // took focus again with its text selected, so the next key replaced
        // the query.
        gallery
        .accessibilityHidden(tileCount == 0)
        .overlay {
            if tileCount == 0 {
                NotchEmptyView(symbol: "magnifyingglass", message: FeatureStrings.clipboard(l10n.language).noResults)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: sections) { _, visible in
            if service.highlightedExtra == nil, !visible.contains(where: { $0 == service.highlightedSection }) {
                service.highlightedSection = visible.first
            }
        }
    }

    private var gallery: some View {
        let columns = service.geometry.sectionColumns(count: tileCount)
        let rows = NotchSectionPaging.rows(count: tileCount, columns: columns)
        let visible = service.geometry.sectionRows(count: tileCount)
        let positions = NotchSectionPaging.positions(rows: rows, visible: visible)
        let first = NotchSectionPaging.clamped(service.sectionRow, rows: rows, visible: visible)
        let shown = first..<(first + visible)
        return HStack(spacing: 0) {
            VStack(spacing: NotchLayout.sectionSpacing) {
                ForEach(0..<rows, id: \.self) { row in
                    let inset = lastRowInset(row: row, rows: rows, columns: columns)
                    HStack(spacing: NotchLayout.sectionSpacing) {
                        ForEach(0..<(inset > 0 ? tileCount - row * columns : columns), id: \.self) { column in
                            let index = row * columns + column
                            if NotchExploreSupport.isEnabled, index < tiles.count {
                                switch tiles[index] {
                                case .module(let module): tile(module, visible: shown.contains(row))
                                case .extra(let extra): panelTile(extra)
                                }
                            } else if index < sections.count {
                                tile(sections[index], visible: shown.contains(row))
                            } else if index < tileCount {
                                panelTile(panelTiles[index - sections.count])
                            } else {
                                Color.clear.frame(maxWidth: .infinity).frame(height: NotchLayout.sectionTileHeight)
                            }
                        }
                    }
                    .padding(.horizontal, inset)
                    .allowsHitTesting(shown.contains(row))
                    .accessibilityHidden(!shown.contains(row))
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { galleryWidth = $0 }
            .offset(y: -CGFloat(first) * Self.pitch)
            .frame(height: NotchLayout.railHeight(rows: visible, rowHeight: NotchLayout.sectionTileHeight,
                                                  spacing: NotchLayout.sectionSpacing), alignment: .top)
            .clipped()
            .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0), value: first)
            .accessibilityScrollAction { edge in
                if edge == .bottom { service.scrollSections(by: 1) }
                else if edge == .top { service.scrollSections(by: -1) }
            }
            indicator(positions: positions, current: first)
                .frame(width: NotchLayout.sectionIndicatorWidth, alignment: .trailing)
        }
        .accessibilityHint(text.sectionKeyboardHint)
    }

    /// The personal gallery centers a last row it does not fill, so five
    /// tiles sit as three over two instead of leaving a hole at one end.
    /// Its tiles keep the others' width.
    private func lastRowInset(row: Int, rows: Int, columns: Int) -> CGFloat {
        let remaining = tileCount - row * columns
        guard NotchHomeSupport.isEnabled, row == rows - 1, remaining > 0, remaining < columns,
              galleryWidth > 0 else { return 0 }
        let spacing = NotchLayout.sectionSpacing
        let tile = (galleryWidth - CGFloat(columns - 1) * spacing) / CGFloat(columns)
        return CGFloat(columns - remaining) * (tile + spacing) / 2
    }

    /// One dot per resting position, the current one lit. Clicking a dot
    /// rests the gallery there; the wheel and the arrow keys step rows. The
    /// column keeps its width when everything fits, so tiles never shift.
    @ViewBuilder private func indicator(positions: Int, current: Int) -> some View {
        if positions > 1 {
            VStack(spacing: 5) {
                ForEach(0..<positions, id: \.self) { position in
                    Button { service.showSectionRow(position) } label: {
                        Circle()
                            .fill(.white.opacity(position == current ? 0.9 : contrast == .increased ? 0.5 : 0.28))
                            .frame(width: 6, height: 6)
                            .frame(width: 12, height: 12)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: current)
            .accessibilityHidden(true)
        } else {
            Color.clear
        }
    }

    /// A tool or panel section, opened in the island; Back comes here again.
    private func panelTile(_ extra: NotchExploreExtra) -> some View {
        let highlighted = service.highlightedExtra == extra
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let title = NotchExploreSupport.title(extra, language: l10n.language)
        let on = extra == .action(.normalMode) && normalMode.isOn
        return Button { service.openExploreTile(.extra(extra)) } label: {
            NotchTileFace(symbol: NotchExploreSupport.symbol(extra), tint: NotchExploreSupport.tint(extra), title: title,
                          current: on)
                .frame(maxWidth: .infinity)
                .frame(height: NotchLayout.sectionTileHeight)
                .modifier(NotchControlSurface(cornerRadius: 16, selected: highlighted))
                .overlay {
                    if highlighted { shape.strokeBorder(.white.opacity(0.55), lineWidth: 1) }
                }
                .contentShape(shape)
        }
        .buttonStyle(NotchButtonStyle(cornerRadius: 16, lifts: false))
        .accessibilityLabel(title)
        .accessibilityAddTraits(on ? .isSelected : [])
        .help(title)
    }

    private func tile(_ module: NotchModule, visible: Bool) -> some View {
        let highlighted = service.highlightedSection == module
        let current = service.selected == module
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button {
            if NotchExploreSupport.isEnabled { service.openExploreTile(.module(module)) } else { service.select(module) }
        } label: {
            NotchTileFace(symbol: module.symbol, tint: Self.tint(for: module), title: module.title(l10n.language),
                          current: current)
                .frame(maxWidth: .infinity)
                .frame(height: NotchLayout.sectionTileHeight)
                .modifier(NotchControlSurface(cornerRadius: 16, selected: highlighted))
                .overlay {
                    if highlighted { shape.strokeBorder(.white.opacity(0.55), lineWidth: 1) }
                }
                .contentShape(shape)
        }
        .buttonStyle(NotchButtonStyle(cornerRadius: 16, lifts: false))
        .accessibilityLabel(module.title(l10n.language))
        .accessibilityAddTraits(current ? .isSelected : [])
        .accessibilityIdentifier("notch.module.\(module.rawValue)")
        // A stepped-away row sits under the header, clipped; it keeps no
        // tooltip there.
        .help(visible ? module.title(l10n.language) : "")
    }

    /// Each page keeps a color of its own, as the system's own apps do, so
    /// a page is found by its color before its name is read. The colors stay
    /// deep enough for a white symbol.
    static func tint(for module: NotchModule) -> Color {
        switch module {
        case .music: return .pink
        case .calendar, .notifications: return .red
        case .timer: return .orange
        case .mixer: return .indigo
        case .clipboard, .scratchpad: return .teal
        case .files, .downloads: return .blue
        case .system: return .green
        case .tools, .agents: return .purple
        case .controls, .captures, .camera, .watch: return .gray
        }
    }
}

/// The gallery's search lives in the header as a magnifier: the field
/// unfolds under the pointer or as soon as something is typed, since the
/// keyboard already goes to it while the gallery is open.
struct NotchSectionSearch: View {
    @ObservedObject var service: NotchService
    /// Infinite fills the room its parent gives it, up to the camera.
    var maximumFieldWidth: CGFloat = 150
    @ObservedObject private var l10n = L10n.shared
    @FocusState private var searching: Bool
    @State private var hovered = false
    @State private var fieldWidth: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var text: NotchStrings { FeatureStrings.notch(l10n.language) }
    private var expanded: Bool { hovered || !service.sectionQuery.isEmpty }

    /// The whole prompt where it fits, otherwise the plain word, and no
    /// prompt where even that would be cut, so the placeholder never ends
    /// in a letter cut in half. The magnifier and the accessibility label
    /// still say what the field is for.
    private var prompt: String {
        let font = NSFont.systemFont(ofSize: 12)
        // The field's text sits a few points inside its frame.
        func fits(_ prompt: String) -> Bool {
            (prompt as NSString).size(withAttributes: [.font: font]).width + 6 <= fieldWidth
        }
        if fits(text.searchSections) { return text.searchSections }
        return fits(l10n.s.actionSearch) ? l10n.s.actionSearch : ""
    }

    var body: some View {
        HStack(spacing: expanded ? 4 : 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(expanded ? .white : .white.opacity(0.55))
                .frame(width: expanded ? 22 : 28, height: 28)
            // The field keeps its focus at a hair's width, so typing filters
            // the gallery before the field has even shown itself.
            TextField(prompt, text: Binding(get: { service.sectionQuery }, set: service.searchSections))
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .focused($searching)
                .frame(maxWidth: expanded ? maximumFieldWidth : 1)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { fieldWidth = $0 }
                .opacity(expanded ? 1 : 0)
                .accessibilityLabel(text.searchSections)
            if !service.sectionQuery.isEmpty {
                Button { service.searchSections(""); searching = true } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(l10n.s.actionClear)
            }
        }
        .padding(.trailing, expanded ? 8 : 0)
        .frame(height: 28)
        .background(.white.opacity(expanded ? 0.07 : 0), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .clipped()
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { hovered = hovering }
        }
        .onTapGesture { searching = true }
        .onAppear { searching = true }
        .help(text.searchSections)
    }
}
