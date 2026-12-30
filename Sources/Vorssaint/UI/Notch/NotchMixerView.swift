// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// The mixer as a desk: the output and microphone faders on the left, one fader per app
/// running sideways, pinned ones first. Every row action of the panel's list
/// is here: the app's menu pins, moves and routes it, Command-drag reorders,
/// a click on a level types a new one. The island's top row holds the output
/// and opens the options: where sound effects and the microphone go, the
/// switches the panel keeps under Options, and the hidden rows.
struct NotchMixerView: View {
    let size: CGSize
    @ObservedObject private var mixer = AppVolumeMixer.shared
    @ObservedObject private var input = AudioInputDeviceManager.shared
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.mixerAppArrangement) private var arrangementValue = ""
    @AppStorage(DefaultsKey.mixerHideInactiveApps) private var hideInactiveApps = false
    @ObservedObject private var use = MixerUseTracker.shared
    @AppStorage(DefaultsKey.mixerSortsByUse) private var sortsByUse = true
    @State private var showingOptions = false
    @State private var editingVolumeID: String?
    @State private var draggingAppID: String?
    @State private var dropTarget: MixerAppDropTarget?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.notchSettingsPreview) private var preview
    @Environment(\.colorSchemeContrast) private var contrast
    private static let masterWidth: CGFloat = 72
    private static let columnWidth: CGFloat = 96
    private var faderHeight: CGFloat { max(NotchLayout.mixerMinimumHeight, size.height) }
    /// A microphone that reports no level has nothing to fade, as in the options.
    private var showsMicrophone: Bool { input.inputVolume != nil }
    private var leadingWidth: CGFloat { showsMicrophone ? Self.masterWidth * 2 + 10 : Self.masterWidth }

    private var arrangement: MixerAppArrangement { MixerAppArrangement(rawValue: arrangementValue) }

    private var ordersByUse: Bool { NotchHomeSupport.isEnabled && sortsByUse }

    /// The same order and the same hidden rows as the panel's list.
    private var apps: [MixerApp] {
        arrangement.ordered(mixer.apps, identity: { $0.persistenceID },
                            priority: ordersByUse ? use.priority : nil).filter { app in
            MixerRoutingSupport.shouldShowApp(isPlaying: app.isPlaying, volume: app.volume,
                                              selectedOutputDeviceUID: app.selectedOutputDeviceUID,
                                              hideInactiveApps: hideInactiveApps)
        }
    }

    var body: some View {
        Group {
            if showingOptions {
                NotchMixerOptions(editingVolumeID: $editingVolumeID)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if NotchHomeSupport.isEnabled {
                list
            } else {
                HStack(alignment: .top, spacing: 10) {
                    NotchMasterFader(height: faderHeight, editingVolumeID: $editingVolumeID)
                        .frame(width: Self.masterWidth)
                    if showsMicrophone {
                        NotchMicrophoneFader(height: faderHeight, editingVolumeID: $editingVolumeID)
                            .frame(width: Self.masterWidth)
                    }
                    Rectangle().fill(.white.opacity(0.12)).frame(width: 1)
                        .accessibilityHidden(true)
                    desk.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // The output and the options sit in the island's top row, beside the
        // camera where they fit, so the faders take the whole page.
        .notchBand(leading: { NotchOutputDeviceMenu(inBand: true) }, trailing: {
            NotchIconButton(symbol: showingOptions ? "xmark" : "slider.horizontal.3",
                            title: showingOptions ? l10n.s.menuClose : l10n.s.keepAwakeOptions,
                            selected: showingOptions, action: toggleOptions)
        })
        .onAppear { mixer.refreshApps(); use.listAppeared() }
        .onDisappear { use.listDisappeared() }
        // Escape closes the options before the island.
        .onChange(of: showingOptions) { _, showing in
            guard !preview else { return }
            NotchService.shared.setPageLayer(.mixer, close: showing ? closeOptions : nil)
        }
        .onDisappear { if !preview { NotchService.shared.setPageLayer(.mixer, close: nil) } }
    }

    private func toggleOptions() {
        editingVolumeID = nil
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { showingOptions.toggle() }
    }

    /// What Escape does: it only ever closes the options.
    private func closeOptions() {
        editingVolumeID = nil
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { showingOptions = false }
    }

    @ViewBuilder private var desk: some View {
        if !AppVolumeMixer.isSupported {
            NotchEmptyView(symbol: NotchModule.mixer.symbol, message: l10n.s.mixerUnavailable)
        } else if mixer.needsPermission {
            permission
        } else if apps.isEmpty {
            NotchEmptyView(symbol: NotchModule.mixer.symbol, message: l10n.s.mixerEmpty)
        } else {
            let apps = apps
            let ids = apps.compactMap(\.persistenceID)
            NotchRail(items: apps, rows: 1, itemWidth: Self.columnWidth,
                      width: size.width - leadingWidth - 21) { app in
                NotchAppFader(app: app, height: faderHeight, editingVolumeID: $editingVolumeID,
                              isPinned: arrangement.isPinned(app.persistenceID),
                              togglePin: { updateArrangement { $0.togglePin(app.persistenceID ?? "") } },
                              moveBack: moveAction(for: app, offset: -1, ids: ids),
                              moveForward: moveAction(for: app, offset: 1, ids: ids))
                    .modifier(MixerAppReorderModifier(
                        id: app.persistenceID,
                        icon: ResponsibleProcess.icon(for: app.ownerPid, pointSize: 32),
                        draggingID: $draggingAppID,
                        target: $dropTarget,
                        dragChanged: { NotchService.shared.fileDragChanged($0, internalDrag: true) },
                        canMove: { source, target in
                            ids.contains(source) && ids.contains(target)
                                && arrangement.isPinned(source) == arrangement.isPinned(target)
                        },
                        move: { source, target, after in
                            updateArrangement { $0.move(source, to: target, after: after, visibleIDs: ids) }
                        },
                        sideways: true))
                    .help(app.name + "\n" + FeatureStrings.mixer(l10n.language).arrange)
            }
        }
    }

    // MARK: Personal lines

    /// The output and the microphone share one row wherever both fit; apps
    /// go two to a row only where each line keeps a long bar.
    private var macColumns: Int { showsMicrophone && size.width >= 380 ? 2 : 1 }
    private var appColumns: Int { size.width >= 700 ? 2 : 1 }

    private enum MacLine: Int, Identifiable, CaseIterable {
        case output, microphone
        var id: Int { rawValue }
    }

    /// The personal mixer: horizontal lines in two glass panels, the Mac,
    /// whose output is the level the volume keys move, and the apps on top of
    /// it, so nothing scrolls sideways and each number says which volume it is.
    private var list: some View {
        let text = NotchMixerListStrings.localized(l10n.language)
        let macLines = showsMicrophone ? MacLine.allCases : [.output]
        return ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                group(text.macTitle, caption: text.macCaption, accessory: { EmptyView() }) {
                    NotchMixerLine.panel(macLines, columns: macColumns) { line in
                        switch line {
                        case .output: NotchMixerOutputLine(editingVolumeID: $editingVolumeID, named: macColumns == 1)
                        case .microphone: NotchMixerMicrophoneLine(editingVolumeID: $editingVolumeID,
                                                                   named: macColumns == 1)
                        }
                    }
                }
                group(text.appsTitle, caption: text.appsCaption, accessory: { appActions }) { appLines }
            }
            .padding(.bottom, 10)
        }
        .notchScrollEdgeFade()
        .onAppear { if !preview { NotchPlayerVolume.shared.start() } }
        .onDisappear { NotchPlayerVolume.shared.stop() }
    }

    private func group<Accessory: View, Content: View>(_ title: String, caption: String,
                                                       @ViewBuilder accessory: () -> Accessory,
                                                       @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center, spacing: 7) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(title.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.7)
                        .foregroundStyle(NotchMixerLine.ink(0.62, contrast))
                    Text(caption)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(NotchMixerLine.ink(0.45, contrast))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 6)
                accessory()
            }
            .padding(.leading, 6)
            .frame(minHeight: 22)
            content()
        }
    }

    /// The apps the list shows that the mixer can set.
    private var settableApps: [MixerApp] { apps.filter { !$0.isBypassed } }

    /// Silence or wake every app at once, and put them all back to normal.
    @ViewBuilder private var appActions: some View {
        let settable = settableApps
        if AppVolumeMixer.isSupported, !mixer.needsPermission, !settable.isEmpty {
            let text = NotchMixerListStrings.localized(l10n.language)
            let anyAudible = settable.contains { $0.volume > 0.001 }
            let allNormal = settable.allSatisfy { MixerRoutingSupport.isUnity($0.volume) }
            HStack(spacing: 4) {
                NotchMixerPillButton(symbol: anyAudible ? "speaker.slash.fill" : "speaker.wave.2.fill",
                                     title: anyAudible ? text.muteAll : text.unmuteAll,
                                     help: text.muteAllHelp) {
                    for app in settable where (app.volume > 0.001) == anyAudible { mixer.toggleMute(app) }
                }
                NotchMixerPillButton(symbol: "arrow.counterclockwise", title: text.resetAll,
                                     help: text.resetAllHelp) {
                    for app in settable where !MixerRoutingSupport.isUnity(app.volume) { mixer.resetVolume(for: app) }
                }
                .disabled(allNormal)
            }
        }
    }

    @ViewBuilder private var appLines: some View {
        if !AppVolumeMixer.isSupported {
            NotchEmptyView(symbol: NotchModule.mixer.symbol, message: l10n.s.mixerUnavailable).frame(height: 90)
        } else if mixer.needsPermission {
            permission
        } else if apps.isEmpty {
            NotchEmptyView(symbol: NotchModule.mixer.symbol, message: l10n.s.mixerEmpty).frame(height: 90)
        } else {
            let apps = apps
            let ids = apps.compactMap(\.persistenceID)
            NotchMixerLine.panel(apps, columns: appColumns) { app in
                NotchMixerAppLine(app: app, editingVolumeID: $editingVolumeID,
                                  isPinned: arrangement.isPinned(app.persistenceID),
                                  togglePin: { updateArrangement { $0.togglePin(app.persistenceID ?? "") } },
                                  moveBack: moveAction(for: app, offset: -1, ids: ids),
                                  moveForward: moveAction(for: app, offset: 1, ids: ids))
                    .modifier(MixerAppReorderModifier(
                        id: app.persistenceID,
                        icon: ResponsibleProcess.icon(for: app.ownerPid, pointSize: 32),
                        draggingID: $draggingAppID,
                        target: $dropTarget,
                        dragChanged: { NotchService.shared.fileDragChanged($0, internalDrag: true) },
                        canMove: { source, target in
                            ids.contains(source) && ids.contains(target)
                                && arrangement.isPinned(source) == arrangement.isPinned(target)
                                && (!ordersByUse || arrangement.isPinned(source))
                        },
                        move: { source, target, after in
                            updateArrangement { $0.move(source, to: target, after: after, visibleIDs: ids) }
                        },
                        sideways: appColumns > 1))
            }
        }
    }

    private func updateArrangement(_ change: (inout MixerAppArrangement) -> Void) {
        var updated = arrangement
        change(&updated)
        arrangementValue = updated.rawValue
    }

    private func moveAction(for app: MixerApp, offset: Int, ids: [String]) -> (() -> Void)? {
        guard let id = app.persistenceID, !ordersByUse || arrangement.isPinned(id),
              arrangement.neighbor(of: id, offset: offset, visibleIDs: ids) != nil else { return nil }
        return { updateArrangement { $0.move(id, offset: offset, visibleIDs: ids) } }
    }

    private var permission: some View {
        HStack(spacing: 14) {
            Image(systemName: "waveform.badge.exclamationmark").font(.system(size: 24, weight: .light))
                .foregroundStyle(.white.opacity(0.65))
                .frame(width: 56, height: 56)
                .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(l10n.s.mixerPermissionBody).font(.system(size: 12)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(l10n.s.permissionOpenSettings) { Permissions.shared.openAudioCaptureSettings() }
                    .buttonStyle(.bordered).controlSize(.small)
            }
        }
        .padding(.horizontal, 8)
    }
}

/// A level that reads as text and, clicked, takes a typed one: the same
/// editor as the panel's rows, so the two agree on what a "150" means.
private struct NotchEditablePercent: View {
    let percent: Int
    let maximum: Int
    let editorID: String
    @Binding var editingID: String?
    let label: String
    var valueLabel: String?
    var inputVolume: Double?
    var tint: Color = .secondary
    var width: CGFloat = 40
    var height: CGFloat = 18
    let commit: (Double) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        EditableVolumePercent(currentPercent: percent, maximumPercent: maximum, width: width, height: height,
                              editorID: editorID, editingID: $editingID, accessibilityLabel: label,
                              valueLabel: valueLabel, inputVolume: inputVolume) {
            Text(valueLabel ?? "\(percent)%")
                .font(.system(size: height > 18 ? 12 : 10, weight: .medium)).monospacedDigit()
                .foregroundStyle(tint)
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: percent)
                // A boost's orange fades in and out with the speaker's.
                .animation(reduceMotion ? nil : .smooth(duration: 0.24), value: tint)
                .frame(maxWidth: .infinity, minHeight: height)
        } onCommit: { commit($0) }
        .frame(height: height)
    }
}

/// Anchor the speaker at the same inset in both button sizes. Let the
/// system draw the whole symbol at the current font weight and scale.
private struct NotchFaderSpeaker: View {
    let volume: Double?
    let maximum: Double
    let muted: Bool
    let tint: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let symbol = MixerRoutingSupport.speakerSymbol(volume: volume, maximum: maximum, muted: muted)
        Image(systemName: symbol)
            .foregroundStyle(muted ? Color.red : tint)
            .contentTransition(reduceMotion ? .identity : .opacity)
            .animation(reduceMotion ? nil : .smooth(duration: 0.24), value: symbol)
            .animation(reduceMotion ? nil : .smooth(duration: 0.24), value: tint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
            .accessibilityHidden(true)
    }
}

/// The system output: its device, level and mute, in the same column shape
/// as the apps beside it.
private struct NotchMasterFader: View {
    let height: CGFloat
    @Binding var editingVolumeID: String?
    @ObservedObject private var mixer = AppVolumeMixer.shared
    @ObservedObject private var l10n = L10n.shared
    private var level: Double? { mixer.systemOutputVolume.map { mixer.systemOutputMuted == true ? 0 : $0 } }
    private var muted: Bool { mixer.systemOutputMuted == true }

    /// The fader already shows the level it sets, so the island's top row
    /// stays in view instead of repeating it.
    private func adjustOutput(volume: Double? = nil, muted: Bool? = nil) {
        NotchService.shared.noteOwnLevelAdjustment(.volume)
        mixer.requestOutputAdjustment(volume: volume, muted: muted)
    }

    var body: some View {
        VStack(spacing: 6) {
            Button {
                if let muted = mixer.systemOutputMuted { adjustOutput(muted: !muted) }
            } label: {
                NotchFaderSpeaker(volume: level, maximum: 1, muted: muted, tint: .white)
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 32, height: 32)
                    .contentShape(Circle())
            }
            .buttonStyle(NotchButtonStyle(cornerRadius: 14))
            .disabled(!mixer.canToggleOutputMute)
            .accessibilityLabel(muted ? l10n.s.actionUnmute : l10n.s.actionMute)
            if let level {
                NotchLevelSlider(value: Binding(get: { level }, set: { adjustOutput(volume: $0) }),
                                 label: l10n.s.mixerSystemOutputTitle, vertical: true, trackThickness: 28)
                    .frame(width: 40, height: NotchMixerFaderLayout.trackHeight(in: height))
                NotchEditablePercent(percent: MixerRoutingSupport.displayPercent(forVolume: level), maximum: 100,
                                     editorID: "notch-system-output", editingID: $editingVolumeID,
                                     label: l10n.s.mixerSystemOutputTitle, height: 28) {
                    adjustOutput(volume: $0)
                }
            } else {
                Text(l10n.s.mixerOutputUnavailable).font(.system(size: 10)).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .top)
    }
}

/// The microphone beside the output: the same column, its mute and level.
private struct NotchMicrophoneFader: View {
    let height: CGFloat
    @Binding var editingVolumeID: String?
    @ObservedObject private var input = AudioInputDeviceManager.shared
    @ObservedObject private var micMute = MicMuteService.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 6) {
            // The mute is its own feature; without it the column keeps the
            // plain icon the options row shows.
            if AppFeature.micMute.isAvailable {
                Button(action: micMute.toggle) {
                    icon(micMute.controlSymbol).foregroundStyle(micMute.isMuted ? Color.red : Color.white)
                }
                .buttonStyle(NotchButtonStyle(cornerRadius: 14))
                .accessibilityLabel(micMute.isMuted ? l10n.s.micUnmuteName : l10n.s.micMuteName)
                .accessibilityValue(micMute.warning?.message ?? "")
                .help(micMute.warning?.message ?? l10n.s.mixerInputTitle)
            } else {
                icon(input.inputVolume == 0 ? "mic.slash.fill" : "mic.fill").foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            if let volume = input.inputVolume {
                let valueLabel = MixerRoutingSupport.inputPercentText(forVolume: volume)
                NotchLevelSlider(value: Binding(get: { volume }, set: { input.setInputVolume($0) }),
                                 label: l10n.s.mixerInputTitle, vertical: true, trackThickness: 28, valueLabel: valueLabel)
                    .frame(width: 40, height: NotchMixerFaderLayout.trackHeight(in: height))
                    .disabled(micMute.isMuted)
                NotchEditablePercent(percent: MixerRoutingSupport.displayPercent(forVolume: volume), maximum: 100,
                                     editorID: "notch-microphone-fader", editingID: $editingVolumeID,
                                     label: l10n.s.mixerInputTitle, valueLabel: valueLabel, inputVolume: volume, height: 28) {
                    input.setInputVolume($0)
                }
                .disabled(micMute.isMuted)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .top)
    }

    private func icon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .medium))
            .contentTransition(.symbolEffect(.replace))
            .animation(reduceMotion ? nil : .smooth(duration: 0.24), value: symbol)
            .frame(width: 32, height: 32)
            .contentShape(Circle())
    }
}

/// Both the output and app columns reserve the same header, gaps and footer.
private enum NotchMixerFaderLayout {
    static func trackHeight(in height: CGFloat) -> CGFloat {
        min(160, max(32, height - 32 - 28 - 6 * 2))
    }
}

private struct NotchOutputDeviceMenu: View {
    var width: CGFloat = 150
    var lines = 1
    /// In the island's top row: one line, as wide as the row leaves it, cut
    /// short beside the camera and whole across a full row.
    var inBand = false
    @ObservedObject private var mixer = AppVolumeMixer.shared
    @ObservedObject private var l10n = L10n.shared
    private var deviceName: String {
        mixer.outputDevices.first(where: { $0.uid == mixer.currentOutputDeviceUID })?.name ?? l10n.s.mixerOutputUnavailable
    }

    private var current: String { mixer.outputSwitchError ?? deviceName }
    private var items: [NotchMenuItem] {
        mixer.outputDevices.filter(\.canBeDefaultOutput).map { device in
            NotchMenuItem(title: device.name, checked: device.uid == mixer.currentOutputDeviceUID) {
                _ = mixer.setUniversalOutputDeviceUID(device.uid)
            }
        }
    }

    var body: some View {
        if inBand {
            NotchMenuButton(title: l10n.s.mixerSystemOutputTitle, items: items, cornerRadius: 9) {
                NotchBandMenuLabel(title: current)
            }
            .help(current)
            .accessibilityValue(current)
        } else {
            NotchDeviceMenu(title: l10n.s.mixerSystemOutputTitle, current: current,
                            width: width, lines: lines, alignment: lines > 1 ? .center : .trailing,
                            items: items)
        }
    }
}

/// Everything the desk leaves out, in one list that scrolls down: where the
/// output, sound effects and the microphone go, the microphone's level, and
/// the panel's options under them.
private struct NotchMixerOptions: View {
    @Binding var editingVolumeID: String?
    @ObservedObject private var mixer = AppVolumeMixer.shared
    @ObservedObject private var input = AudioInputDeviceManager.shared
    @ObservedObject private var audioPriority = AudioPriorityService.shared
    @ObservedObject private var micMute = MicMuteService.shared
    @ObservedObject private var l10n = L10n.shared
    private var outputDevices: [MixerOutputDevice] { mixer.outputDevices.filter(\.canBeDefaultOutput) }
    private var soundEffectsDevices: [MixerOutputDevice] { mixer.outputDevices.filter(\.canBeDefaultSystemOutput) }
    private var soundEffectsName: String {
        mixer.outputDevices.first(where: { $0.uid == mixer.currentSystemSoundOutputDeviceUID })?.name ?? l10n.s.mixerOutputUnavailable
    }
    private var microphoneName: String {
        guard let uid = selectedMicrophoneUID else { return l10n.s.mixerOutputDefault }
        return input.inputDevices.first(where: { $0.uid == uid })?.name ?? l10n.s.mixerInputUnavailable
    }
    private var selectedMicrophoneUID: String? {
        MixerRoutingSupport.selectedInputDeviceUID(
            preferredUID: input.preferredInputDeviceUID,
            currentUID: input.currentInputDeviceUID,
            priorityIsActive: audioPriority.inputPriorityEnabled)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    row(l10n.s.mixerSystemOutputTitle, symbol: "speaker.wave.2") { NotchOutputDeviceMenu(width: 200) }
                    if outputDevices.isEmpty {
                        message(l10n.s.mixerSystemOutputNoDevices, systemImage: "speaker.slash")
                    }
                    if let error = mixer.outputSwitchError {
                        message(String(format: l10n.s.mixerSystemOutputErrorFormat, error),
                                systemImage: "exclamationmark.triangle")
                    }
                    row(l10n.s.mixerSoundEffectsOutputTitle, symbol: "bell") {
                        NotchDeviceMenu(title: l10n.s.mixerSoundEffectsOutputTitle, current: soundEffectsName,
                                        width: 200, lines: 1, alignment: .trailing,
                                        items: soundEffectsDevices.map { device in
                                            NotchMenuItem(title: device.name,
                                                          checked: device.uid == mixer.currentSystemSoundOutputDeviceUID) {
                                                _ = mixer.setSystemSoundOutputDeviceUID(device.uid)
                                            }
                                        })
                    }
                    if soundEffectsDevices.isEmpty {
                        message(l10n.s.mixerSystemOutputNoDevices, systemImage: "bell.slash")
                    }
                    microphone
                }
                Divider().overlay(.white.opacity(0.12))
                MixerOptionsControls()
            }
            .padding(.trailing, 4)
            .padding(.bottom, 4)
        }
        .scrollIndicators(.automatic)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private var microphone: some View {
        row(l10n.s.mixerInputTitle, symbol: micMute.controlSymbol) {
            NotchDeviceMenu(title: l10n.s.mixerInputTooltip, current: microphoneName, width: 200, lines: 1, alignment: .trailing,
                            items: [NotchMenuItem(title: l10n.s.mixerOutputDefault, checked: selectedMicrophoneUID == nil) {
                                guard !audioPriority.inputPriorityEnabled else { return }
                                input.setPreferredInputDeviceUID(nil)
                            }] + input.inputDevices.map { device in
                                NotchMenuItem(title: device.name, checked: device.uid == selectedMicrophoneUID) {
                                    if audioPriority.inputPriorityEnabled {
                                        input.setCurrentInputDeviceUID(device.uid)
                                    } else {
                                        input.setPreferredInputDeviceUID(device.uid)
                                    }
                                }
                            } + (!audioPriority.inputPriorityEnabled
                                 && input.preferredUnavailable && input.preferredInputDeviceUID != nil
                                 ? [NotchMenuItem(title: l10n.s.mixerInputUnavailable, checked: true)] : []))
        }
        if let volume = input.inputVolume {
            let valueLabel = MixerRoutingSupport.inputPercentText(forVolume: volume)
            HStack(spacing: 8) {
                // The mute is its own feature; without it the row keeps the
                // plain icon the panel's row shows.
                if AppFeature.micMute.isAvailable {
                    Button(action: micMute.toggle) {
                        Image(systemName: micMute.controlSymbol)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(micMute.isMuted ? Color.red : Color.white)
                            .frame(width: 18, height: 18)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(NotchButtonStyle(cornerRadius: 6))
                    .accessibilityLabel(micMute.isMuted ? l10n.s.micUnmuteName : l10n.s.micMuteName)
                } else {
                    Image(systemName: volume == 0 ? "mic.slash.fill" : "mic.fill")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 18, height: 18)
                        .accessibilityHidden(true)
                }
                NotchLevelSlider(value: Binding(get: { volume }, set: { input.setInputVolume($0) }),
                                 label: l10n.s.mixerInputTitle, valueLabel: valueLabel)
                    .frame(height: 22)
                    .disabled(micMute.isMuted)
                NotchEditablePercent(percent: MixerRoutingSupport.displayPercent(forVolume: volume), maximum: 100,
                                     editorID: "notch-microphone-input", editingID: $editingVolumeID,
                                     label: l10n.s.mixerInputTitle, valueLabel: valueLabel, inputVolume: volume) {
                    input.setInputVolume($0)
                }
                .disabled(micMute.isMuted)
            }
            .frame(height: 22)
        }
        if input.inputDevices.isEmpty {
            message(l10n.s.mixerInputNoDevices, systemImage: "mic.slash")
        } else if !audioPriority.inputPriorityEnabled, input.preferredUnavailable {
            message(l10n.s.mixerInputFallback, systemImage: "mic.badge.xmark")
        } else if let lastError = input.lastError {
            message(String(format: l10n.s.mixerInputErrorFormat, lastError), systemImage: "exclamationmark.triangle")
        }
        if let warning = micMute.warning {
            message(warning.message, systemImage: "exclamationmark.triangle")
        }
    }

    private func row<Menu: View>(_ title: String, symbol: String, @ViewBuilder menu: () -> Menu) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary).frame(width: 18)
            Text(title).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            Spacer(minLength: 4)
            menu()
        }
        .frame(height: 22)
    }

    private func message(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.system(size: 9.5))
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// One app: an icon with actions beside it, a fader and level. The track ticks at unity, and the
/// fader turns amber in the boost range the way the panel's slider does.
/// The panel row's menu, output picker and context menu fold into the
/// column's own menu, with the route shown as a badge on the icon.
private struct NotchAppFader: View {
    let app: MixerApp
    let height: CGFloat
    @Binding var editingVolumeID: String?
    let isPinned: Bool
    let togglePin: () -> Void
    let moveBack: (() -> Void)?
    let moveForward: (() -> Void)?
    @ObservedObject private var mixer = AppVolumeMixer.shared
    @ObservedObject private var l10n = L10n.shared
    private var strings: MixerFeatureStrings { FeatureStrings.mixer(l10n.language) }
    private var percent: Int { MixerRoutingSupport.displayPercent(forAppVolume: app.volume) }
    private var canResetVolume: Bool { mixer.canResetVolume(for: app) }
    private var sharingStrings: MixerScreenSharingStrings { .localized(l10n.language) }
    private var boosting: Bool { percent > 100 }
    private var muted: Bool { app.volume <= 0.001 }
    private var routed: Bool { !app.isBypassed && app.selectedOutputDeviceUID != nil }
    private var routeDescription: String {
        if app.outputDeviceUnavailable { return l10n.s.mixerOutputFallback }
        return mixer.outputDevices.first(where: { $0.uid == app.selectedOutputDeviceUID })?.name
            ?? l10n.s.mixerOutputUnavailable
    }

    var body: some View {
        VStack(spacing: 6) {
            icon
                .frame(maxWidth: .infinity)
                .frame(height: 32)
                .help(app.supportsVolumeOverride && !app.isBypassed ? sharingStrings.sharingWarning : app.name)
                .overlay(alignment: .trailing) {
                    if app.persistenceID != nil || !app.isBypassed { actionsMenu }
                }
                .overlay(alignment: .leading) {
                    if isPinned {
                        Image(systemName: "pin.fill").font(.system(size: 9)).foregroundStyle(.secondary)
                            .accessibilityLabel(strings.pinFirst)
                    }
                }
            if app.isBypassed {
                Text(app.supportsVolumeOverride ? sharingStrings.protectedCaption : l10n.s.mixerBypassedCaption)
                    .font(.system(size: 9)).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                NotchLevelSlider(value: Binding(get: { app.volume }, set: { mixer.setVolume($0, for: app) }),
                                 label: app.name, range: 0...AppVolumeMixer.maxVolume,
                                 tint: boosting ? .orange : .white, vertical: true, trackThickness: 28, marker: 1,
                                 valueLabel: "\(percent)%")
                    .frame(width: 40, height: NotchMixerFaderLayout.trackHeight(in: height))
                NotchEditablePercent(percent: percent, maximum: Int(AppVolumeMixer.maxVolume * 100),
                                     editorID: "notch-app:\(app.volumeEditorID)", editingID: $editingVolumeID,
                                     label: app.name, inputVolume: app.volume, tint: boosting ? .orange : .secondary,
                                     height: 28) {
                    mixer.setVolume($0, for: app, keepingUnityTap: false)
                }
                .frame(maxWidth: .infinity)
                .overlay(alignment: .leading) {
                    Button { mixer.resetVolume(for: app) } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(boosting ? Color.orange : Color.secondary)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(NotchButtonStyle(cornerRadius: 5))
                    .opacity(canResetVolume ? 1 : 0)
                    .disabled(!canResetVolume)
                    .help(l10n.s.mixerResetTooltip)
                    .accessibilityLabel(l10n.s.mixerResetTooltip)
                }
                .overlay(alignment: .trailing) {
                    Button { mixer.toggleMute(app) } label: {
                        NotchFaderSpeaker(volume: app.volume, maximum: AppVolumeMixer.maxVolume,
                                          muted: muted, tint: boosting ? .orange : .secondary)
                            .font(.system(size: 12, weight: .medium))
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(NotchButtonStyle(cornerRadius: 5))
                    .accessibilityLabel(muted ? l10n.s.actionUnmute : l10n.s.actionMute)
                }
                .frame(height: 28)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .top)
        .contextMenu { actions }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(app.name)
        .accessibilityValue("\(percent)%")
        .accessibilityAction(named: Text(strings.moveLeft)) { moveBack?() }
        .accessibilityAction(named: Text(strings.moveRight)) { moveForward?() }
    }

    private var icon: some View {
        ZStack(alignment: .bottomTrailing) {
            Image(nsImage: ResponsibleProcess.icon(for: app.ownerPid, pointSize: 32))
                .resizable()
                .frame(width: 28, height: 28)
            if app.isPlaying {
                Circle().fill(.green).frame(width: 7, height: 7)
                    .overlay(Circle().stroke(.black, lineWidth: 1.2))
                    .offset(x: 1, y: 1)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .bottomLeading) {
            // An app sent to its own device wears the route on its icon; the
            // panel's row shows the picker itself, which the column has no
            // room for.
            if routed {
                Image(systemName: app.outputDeviceUnavailable ? "exclamationmark.triangle.fill" : "arrow.triangle.branch")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(app.outputDeviceUnavailable ? Color.orange : Color.white)
                    .frame(width: 12, height: 12)
                    .background(.black, in: Circle())
                    .offset(x: -2, y: 1)
                    .help(routeDescription)
                    .accessibilityLabel(routeDescription)
            }
        }
    }

    private var actionsMenu: some View {
        Menu { actions } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.7))
                .frame(width: 24, height: 28)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(strings.actions)
        .accessibilityLabel("\(strings.actions): \(app.name)")
    }

    private var actions: some View {
        NotchMixerAppActions(app: app, isPinned: isPinned, togglePin: togglePin,
                             moveBack: moveBack, moveForward: moveForward)
    }
}

/// An app's actions, the same in the desk's columns and the personal lines:
/// pin and move it, let a call app be controlled, route it, reset, hide.
private struct NotchMixerAppActions: View {
    let app: MixerApp
    let isPinned: Bool
    let togglePin: () -> Void
    let moveBack: (() -> Void)?
    let moveForward: (() -> Void)?
    @ObservedObject private var mixer = AppVolumeMixer.shared
    private var canResetVolume: Bool { mixer.canResetVolume(for: app) }
    @ObservedObject private var l10n = L10n.shared
    private var strings: MixerFeatureStrings { FeatureStrings.mixer(l10n.language) }
    private var sharingStrings: MixerScreenSharingStrings { .localized(l10n.language) }
    private var percent: Int { MixerRoutingSupport.displayPercent(forVolume: app.volume) }

    var body: some View {
        content
    }

    @ViewBuilder private var content: some View {
        if app.persistenceID != nil {
            Button(action: togglePin) {
                Label(isPinned ? strings.unpin : strings.pinFirst, systemImage: isPinned ? "pin.slash" : "pin")
            }
            Button { moveBack?() } label: { Label(strings.moveLeft, systemImage: "arrow.left") }
                .disabled(moveBack == nil)
            Button { moveForward?() } label: { Label(strings.moveRight, systemImage: "arrow.right") }
                .disabled(moveForward == nil)
        }
        if app.supportsVolumeOverride {
            Divider()
            Toggle(sharingStrings.allowVolumeControl, isOn: Binding(
                get: { !app.isBypassed },
                set: { mixer.setCallAppVolumeControl($0, for: app) }))
                .help(sharingStrings.sharingWarning)
        }
        if !app.isBypassed {
            if app.persistenceID != nil { Divider() }
            Picker(l10n.s.mixerOutputTooltip, selection: outputSelection) {
                Text(l10n.s.mixerOutputDefault).tag(MixerRoutingSupport.systemDefaultSelectionID)
                ForEach(mixer.outputDevices) { device in
                    Text(device.isDefault ? "\(device.name) (\(l10n.s.mixerOutputCurrent))" : device.name).tag(device.uid)
                }
                if let selected = app.selectedOutputDeviceUID,
                   MixerRoutingSupport.needsUnavailableOutputRow(selectedUID: selected,
                                                                 isUnavailable: app.outputDeviceUnavailable,
                                                                 listedUIDs: mixer.outputDevices.map(\.uid)) {
                    Text(l10n.s.mixerOutputUnavailable).tag(selected)
                }
                if mixer.outputDevices.contains(where: { MixerRoutingSupport.isAirPlaySentinel($0.uid) }) {
                    Divider()
                    Text(l10n.s.mixerAirPlayChooseSpeaker).tag(MixerRoutingSupport.airPlaySpeakerChoiceID)
                }
            }
            .pickerStyle(.menu)
            Divider()
            Button(l10n.s.mixerResetTooltip) { mixer.resetVolume(for: app) }
                .disabled(!canResetVolume)
        }
        if app.persistenceID != nil {
            Divider()
            Button(l10n.s.mixerHideFromList) { mixer.hideFromList(app) }
        }
    }

    private var outputSelection: Binding<String> {
        Binding(
            get: { app.selectedOutputDeviceUID ?? MixerRoutingSupport.systemDefaultSelectionID },
            set: { selection in
                mixer.setOutputDeviceUID(selection == MixerRoutingSupport.systemDefaultSelectionID ? nil : selection,
                                         for: app)
            }
        )
    }
}

// MARK: - Personal lines

/// The look every personal line shares: one row in a glass panel, what it
/// is on the left, a thin bar with a knob to take hold of across the middle
/// and its level at the end. The wheel only ever scrolls the list; a level
/// moves by dragging, clicking or typing it.
private enum NotchMixerLine {
    static let trackThickness: CGFloat = 4
    static let sliderHeight: CGFloat = 17
    static let iconSide: CGFloat = 24
    /// The least a control under the pointer answers to.
    static let target: CGFloat = 28
    static let nameWidth: CGFloat = 112
    static let percentWidth: CGFloat = 38
    static let hairline = Color.white.opacity(0.1)
    /// Concentric with the island's 28-point corners twelve points in, and
    /// the hover wash concentric with the panel.
    static let panelRadius: CGFloat = 16
    static let panelInset: CGFloat = 2
    static var rowRadius: CGFloat { panelRadius - panelInset - 1 }
    /// An app that is quiet steps back, so the one sounding leads the eye,
    /// still well clear of the glass behind it.
    static let quietLevel = Color(white: 0.68)

    /// Text over clear glass stays legible whatever lies behind the island,
    /// and more so with Increase Contrast.
    static func ink(_ level: Double, _ contrast: ColorSchemeContrast) -> Color {
        .white.opacity(contrast == .increased ? min(1, level + 0.25) : level)
    }

    /// The rows of one group share a single glass panel, split by hairlines,
    /// one or two to a row.
    static func panel<Item: Identifiable, Row: View>(_ items: [Item], columns: Int,
                                                     @ViewBuilder row: @escaping (Item) -> Row) -> some View {
        let columns = max(1, columns)
        let grid = Array(repeating: GridItem(.flexible(), spacing: 0, alignment: .top), count: columns)
        return LazyVGrid(columns: grid, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                row(item)
                    .overlay(alignment: .top) {
                        if index >= columns {
                            Rectangle().fill(hairline).frame(height: 0.5).padding(.horizontal, 12)
                                .accessibilityHidden(true)
                        }
                    }
                    .overlay(alignment: .leading) {
                        if index % columns != 0 {
                            Rectangle().fill(hairline).frame(width: 0.5).padding(.vertical, 9)
                                .accessibilityHidden(true)
                        }
                    }
            }
        }
        .padding(panelInset)
        .modifier(NotchControlSurface(cornerRadius: panelRadius))
    }

    static func row<Content: View>(hovering: Bool, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 9) { content() }
            .padding(.leading, 8)
            .padding(.trailing, 6)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background {
                RoundedRectangle(cornerRadius: rowRadius, style: .continuous)
                    .fill(.white.opacity(hovering ? 0.05 : 0))
                    .padding(1)
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
    }

    /// The name, and under it what the level belongs to in a quieter voice.
    static func name(_ title: String, detail: String?, detailHelp: String? = nil,
                     badge: String? = nil, quiet: Bool = false) -> some View {
        NotchMixerLineName(title: title, detail: detail, detailHelp: detailHelp, badge: badge, quiet: quiet)
    }
}

/// The name, and under it what the level belongs to in a quieter voice.
private struct NotchMixerLineName: View {
    let title: String
    let detail: String?
    let detailHelp: String?
    let badge: String?
    let quiet: Bool
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(NotchMixerLine.ink(quiet ? 0.66 : 0.95, contrast))
                    .lineLimit(1)
                if let badge {
                    Image(systemName: badge).font(.system(size: 7, weight: .semibold))
                        .foregroundStyle(NotchMixerLine.ink(0.55, contrast))
                }
            }
            if let detail {
                Text(detail)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(NotchMixerLine.ink(0.55, contrast))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(detailHelp ?? detail)
            }
        }
        .frame(width: NotchMixerLine.nameWidth, alignment: .leading)
    }
}

extension NotchMixerLine {
    static func level(_ value: Binding<Double>, label: String, range: ClosedRange<Double> = 0...1,
                      tint: Color = .white, marker: Double? = nil, valueLabel: String? = nil,
                      eases: Bool = false) -> some View {
        NotchMixerLevel(value: value, label: label, range: range, tint: tint, marker: marker,
                        valueLabel: valueLabel, eases: eases)
            .frame(height: sliderHeight)
            .frame(maxWidth: .infinity)
    }
}

/// A mixer level, its knob in Liquid Glass where the island shows glass.
private struct NotchMixerLevel: View {
    @Binding var value: Double
    let label: String
    let range: ClosedRange<Double>
    let tint: Color
    let marker: Double?
    let valueLabel: String?
    let eases: Bool
    @Environment(\.notchGlassSurface) private var glassSurface

    var body: some View {
        NotchLevelSlider(value: $value, label: label, range: range, tint: tint,
                         trackThickness: NotchMixerLine.trackThickness,
                         marker: marker, valueLabel: valueLabel, easesChanges: eases,
                         scrollable: false, knob: true, glassKnob: NotchGlassControls.shown(on: glassSurface),
                         boostTint: .orange)
    }
}

/// The Mac's lines lead with their symbol on a round tile; a click mutes.
/// Every button here answers the pointer as the island's others do, lifting
/// under it and settling when pressed, over at least a 28-point target.
private struct NotchMixerGlyphToggle: View {
    let symbol: String
    let muted: Bool
    let label: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.notchGlassSurface) private var glassSurface

    var body: some View {
        let glass = NotchGlassControls.shown(on: glassSurface)
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(muted || isEnabled ? 0.95 : 0.45))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: NotchMixerLine.iconSide, height: NotchMixerLine.iconSide)
                .modifier(NotchGlassPlate(glass: glass, tint: muted ? .red.opacity(0.85) : nil) {
                    $0.background(Circle().fill(muted ? Color.red.opacity(0.85)
                                                : .white.opacity(contrast == .increased ? 0.24 : 0.14)))
                })
                .frame(width: NotchMixerLine.target, height: NotchMixerLine.target)
                .contentShape(Circle())
        }
        .buttonStyle(NotchButtonStyle(cornerRadius: NotchMixerLine.target / 2, lifts: !glass, highlights: !glass))
        .help(label)
        .accessibilityLabel(label)
    }
}

/// A small labelled action in a group's heading.
private struct NotchMixerPillButton: View {
    let symbol: String
    let title: String
    let help: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 9, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(.white.opacity(isEnabled ? 0.9 : 0.4))
            .padding(.horizontal, 9)
            .frame(height: 22)
            .background(Capsule().fill(.white.opacity(contrast == .increased ? 0.2 : 0.1)))
            .overlay {
                if contrast == .increased {
                    Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 0.5)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(NotchButtonStyle(cornerRadius: 11))
        .fixedSize()
        .help(help)
        .accessibilityLabel(title)
        .accessibilityHint(help)
    }
}

/// An app's own mute, at the end of its line: red while it is silenced.
private struct NotchMixerMuteButton: View {
    let muted: Bool
    let label: String
    let action: () -> Void
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Button(action: action) {
            Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(muted ? Color.red : .white.opacity(contrast == .increased ? 0.9 : 0.65))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 24, height: 24)
                .background(Circle().fill(muted ? Color.red.opacity(0.2) : .clear))
                .frame(width: NotchMixerLine.target, height: NotchMixerLine.target)
                .contentShape(Circle())
        }
        .buttonStyle(NotchButtonStyle(cornerRadius: NotchMixerLine.target / 2))
        .help(label)
        .accessibilityLabel(label)
    }
}

/// The Mac's output: the level the volume keys move and its mute. Beside the
/// microphone it is only its symbol, bar and level; alone it is named too.
private struct NotchMixerOutputLine: View {
    @Binding var editingVolumeID: String?
    var named = true
    @ObservedObject private var mixer = AppVolumeMixer.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var hovering = false
    private var level: Double? { mixer.systemOutputVolume.map { mixer.systemOutputMuted == true ? 0 : $0 } }
    private var muted: Bool { mixer.systemOutputMuted == true }
    private var deviceName: String {
        mixer.outputDevices.first(where: { $0.uid == mixer.currentOutputDeviceUID })?.name ?? l10n.s.mixerOutputUnavailable
    }

    private func adjust(volume: Double? = nil, muted: Bool? = nil) {
        NotchService.shared.noteOwnLevelAdjustment(.volume)
        mixer.requestOutputAdjustment(volume: volume, muted: muted)
    }

    private var symbol: String {
        if muted { return "speaker.slash.fill" }
        guard let level else { return "speaker.fill" }
        return level < 0.01 ? "speaker.fill" : level < 0.34 ? "speaker.wave.1.fill"
            : level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
    }

    var body: some View {
        NotchMixerLine.row(hovering: hovering) {
            NotchMixerGlyphToggle(symbol: symbol, muted: muted,
                                  label: muted ? l10n.s.actionUnmute : l10n.s.actionMute) {
                if let muted = mixer.systemOutputMuted { adjust(muted: !muted) }
            }
            .disabled(!mixer.canToggleOutputMute)
            if named { NotchMixerLine.name(l10n.s.mixerSystemOutputTitle, detail: deviceName) }
            if let level {
                NotchMixerLine.level(Binding(get: { level }, set: { adjust(volume: $0) }),
                                     label: l10n.s.mixerSystemOutputTitle, eases: true)
                NotchEditablePercent(percent: MixerRoutingSupport.displayPercent(forVolume: level), maximum: 100,
                                     editorID: "notch-line-output", editingID: $editingVolumeID,
                                     label: l10n.s.mixerSystemOutputTitle, tint: .white.opacity(0.8),
                                     width: NotchMixerLine.percentWidth, height: 16) { adjust(volume: $0) }
            } else {
                Text(l10n.s.mixerOutputUnavailable).font(.system(size: 10)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .help(l10n.s.mixerSystemOutputTitle + ": " + deviceName)
    }
}

/// The microphone, the same line: its mute, its bar and its level.
private struct NotchMixerMicrophoneLine: View {
    @Binding var editingVolumeID: String?
    var named = true
    @ObservedObject private var input = AudioInputDeviceManager.shared
    @ObservedObject private var micMute = MicMuteService.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var hovering = false
    private var deviceName: String? {
        let uid = input.effectiveInputDeviceUID ?? input.currentInputDeviceUID
        return input.inputDevices.first(where: { $0.uid == uid })?.name
    }

    var body: some View {
        NotchMixerLine.row(hovering: hovering) {
            if AppFeature.micMute.isAvailable {
                NotchMixerGlyphToggle(symbol: micMute.isMuted ? "mic.slash.fill" : "mic.fill", muted: micMute.isMuted,
                                      label: micMute.isMuted ? l10n.s.micUnmuteName : l10n.s.micMuteName,
                                      action: micMute.toggle)
            } else {
                NotchMixerGlyphToggle(symbol: input.inputVolume == 0 ? "mic.slash.fill" : "mic.fill", muted: false,
                                      label: l10n.s.mixerInputTitle) {}
                    .disabled(true)
            }
            if named { NotchMixerLine.name(l10n.s.mixerInputTitle, detail: deviceName) }
            if let volume = input.inputVolume {
                let valueLabel = MixerRoutingSupport.inputPercentText(forVolume: volume)
                NotchMixerLine.level(Binding(get: { volume }, set: { input.setInputVolume($0) }),
                                     label: l10n.s.mixerInputTitle, valueLabel: valueLabel)
                    .disabled(micMute.isMuted)
                NotchEditablePercent(percent: MixerRoutingSupport.displayPercent(forVolume: volume), maximum: 100,
                                     editorID: "notch-line-microphone", editingID: $editingVolumeID,
                                     label: l10n.s.mixerInputTitle, valueLabel: valueLabel, inputVolume: volume,
                                     tint: .white.opacity(0.8), width: NotchMixerLine.percentWidth,
                                     height: 16) { input.setInputVolume($0) }
                    .disabled(micMute.isMuted)
            }
        }
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .help(micMute.warning?.message ?? [l10n.s.mixerInputTitle, deviceName].compactMap { $0 }.joined(separator: ": "))
    }
}

/// An app's icon: faded while it is silenced, with a green dot while it
/// plays and a mark when it is sent to another output.
private struct NotchMixerAppIcon: View {
    let app: MixerApp
    let muted: Bool
    let routed: Bool
    let routeDescription: String
    private var side: CGFloat { NotchMixerLine.iconSide }

    var body: some View {
        Image(nsImage: ResponsibleProcess.icon(for: app.ownerPid, pointSize: 32))
            .resizable()
            .frame(width: side, height: side)
            .saturation(muted ? 0 : 1)
            .opacity(muted ? 0.5 : 1)
            .overlay(alignment: .bottomTrailing) {
                if app.isPlaying && !muted {
                    Circle().fill(.green).frame(width: 7, height: 7)
                        .overlay(Circle().stroke(.black, lineWidth: 1.2))
                        .offset(x: 2, y: 2)
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if routed {
                    Image(systemName: app.outputDeviceUnavailable ? "exclamationmark.triangle.fill" : "arrow.triangle.branch")
                        .font(.system(size: 6, weight: .bold))
                        .foregroundStyle(app.outputDeviceUnavailable ? Color.orange : Color.white)
                        .frame(width: 12, height: 12)
                        .background(.black, in: Circle())
                        .overlay(Circle().stroke(.black.opacity(0.6), lineWidth: 1))
                        .offset(x: -2, y: 3)
                        .help(routeDescription)
                        .accessibilityLabel(routeDescription)
                }
            }
            .animation(.easeOut(duration: 0.2), value: muted)
            .accessibilityHidden(!routed)
    }
}

/// One app as a line: its icon, its name, its bar, its level and its mute,
/// and its menu at the end while the pointer is over it. A player that answers for
/// its own volume, as Music does, shows that one, so the line and the
/// player's slider always agree; other apps show Vorssaint's level for them,
/// on top of the Mac's, with the part past 100% in orange.
private struct NotchMixerAppLine: View {
    let app: MixerApp
    @Binding var editingVolumeID: String?
    let isPinned: Bool
    let togglePin: () -> Void
    let moveBack: (() -> Void)?
    let moveForward: (() -> Void)?
    @ObservedObject private var mixer = AppVolumeMixer.shared
    @ObservedObject private var player = NotchPlayerVolume.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var hovering = false
    private var text: NotchMixerListStrings { .localized(l10n.language) }
    private var sharingStrings: MixerScreenSharingStrings { .localized(l10n.language) }
    private var playerLevel: Double? { player.pid == app.ownerPid ? player.volume : nil }
    private var percent: Int { MixerRoutingSupport.displayPercent(forVolume: playerLevel ?? app.volume) }
    private var boosting: Bool { playerLevel == nil && percent > 100 }
    private var muted: Bool { app.volume <= 0.001 }
    /// Not sounding, or silenced: the line steps back.
    private var quiet: Bool { !app.isPlaying || muted }
    private var routed: Bool { !app.isBypassed && app.selectedOutputDeviceUID != nil }
    private var routeDescription: String {
        if app.outputDeviceUnavailable { return l10n.s.mixerOutputFallback }
        return mixer.outputDevices.first(where: { $0.uid == app.selectedOutputDeviceUID })?.name
            ?? l10n.s.mixerOutputUnavailable
    }

    private var detail: (text: String, help: String)? {
        if playerLevel != nil { return (text.ownVolume, text.ownVolumeHelp) }
        if routed { return (routeDescription, routeDescription) }
        return nil
    }

    private func setLevel(_ value: Double) {
        if playerLevel != nil { player.set(value) } else { mixer.setVolume(value, for: app) }
    }

    var body: some View {
        NotchMixerLine.row(hovering: hovering) {
            NotchMixerAppIcon(app: app, muted: muted, routed: routed, routeDescription: routeDescription)
            NotchMixerLine.name(app.name, detail: detail?.text, detailHelp: detail?.help,
                                badge: isPinned ? "pin.fill" : nil, quiet: quiet)
            if app.isBypassed {
                Text(app.supportsVolumeOverride ? sharingStrings.protectedCaption : l10n.s.mixerBypassedCaption)
                    .font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                NotchMixerLine.level(Binding(get: { playerLevel ?? app.volume }, set: { setLevel($0) }),
                                     label: app.name,
                                     range: playerLevel == nil ? 0...AppVolumeMixer.maxVolume : 0...1,
                                     tint: quiet ? NotchMixerLine.quietLevel : .white,
                                     marker: playerLevel == nil ? 1 : nil, valueLabel: "\(percent)%")
                NotchEditablePercent(percent: percent,
                                     maximum: playerLevel == nil ? Int(AppVolumeMixer.maxVolume * 100) : 100,
                                     editorID: "notch-line-app:\(app.id)", editingID: $editingVolumeID,
                                     label: app.name, inputVolume: playerLevel ?? app.volume,
                                     tint: boosting ? .orange : .white.opacity(quiet ? 0.62 : 0.85),
                                     width: NotchMixerLine.percentWidth, height: 16) { setLevel($0) }
                NotchMixerMuteButton(muted: muted, label: muted ? l10n.s.actionUnmute : l10n.s.actionMute) {
                    mixer.toggleMute(app)
                }
            }
            if app.persistenceID != nil || !app.isBypassed {
                menu
                    .opacity(hovering ? 1 : 0)
                    .allowsHitTesting(hovering)
            }
        }
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .help(app.supportsVolumeOverride && !app.isBypassed ? sharingStrings.sharingWarning : app.name)
        .contextMenu { actions }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(app.name)
        .accessibilityValue("\(percent)%")
    }

    private var actions: some View {
        NotchMixerAppActions(app: app, isPinned: isPinned, togglePin: togglePin,
                             moveBack: moveBack, moveForward: moveForward)
    }

    private var menu: some View {
        Menu { actions } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.7))
                .frame(width: 20, height: NotchMixerLine.target)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(FeatureStrings.mixer(l10n.language).actions)
        .accessibilityLabel("\(FeatureStrings.mixer(l10n.language).actions): \(app.name)")
    }
}
