// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import ApplicationServices
import CoreGraphics

/// Opens Apps (Launchpad), Mission Control or the app's windows on a modifier
/// + right or middle click, the way LinearMouse does. A matched press is
/// taken whole: its Down, drags and Up never reach the app, so no context
/// menu or middle click leaks out. Nothing is installed while the switch is
/// off or no button has an action. Requires Accessibility.
final class MouseModifierClickService {
    static let shared = MouseModifierClickService()

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var preferences = MouseModifierClickSupport.preferences()
    /// Buttons whose current press was taken; their Up belongs to us too.
    private var consumedButtons: Set<Int64> = []

    private init() {
        SessionActivity.shared.onChange { [weak self] active in
            guard let self else { return }
            if active { self.syncWithPreferences() } else { self.stop() }
        }
    }

    func syncWithPreferences() {
        preferences = MouseModifierClickSupport.preferences()
        let shouldRun = SessionActivitySupport.tapShouldRun(
            featureWanted: MouseModifierClickSupport.isEnabled() && !InputDefaultsSupport.isOn,
            accessibilityGranted: AXIsProcessTrusted(),
            sessionIsActive: SessionActivity.shared.isActive)
        guard shouldRun else {
            stop()
            return
        }
        if let tap, !CGEvent.tapIsEnabled(tap: tap) { stop() }
        start()
    }

    func suspend() { stop() }

    private func start() {
        guard tap == nil else { return }
        let types: [CGEventType] = [.rightMouseDown, .rightMouseUp, .rightMouseDragged,
                                    .otherMouseDown, .otherMouseUp, .otherMouseDragged]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }
        // Served off the main thread (MainHandledTap), so a busy main thread
        // never holds every click on the Mac behind this tap.
        guard let tap = MainHandledTap.create(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, userInfo in
                guard let userInfo else { return Unmanaged.passUnretained(event) }
                let service = Unmanaged<MouseModifierClickService>.fromOpaque(userInfo).takeUnretainedValue()
                return service.handle(type: type, event: event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return }
        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        MainHandledTap.serve(source)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func stop() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        MainHandledTap.retire(tap, source: runLoopSource)
        tap = nil
        runLoopSource = nil
        consumedButtons.removeAll()
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // Releases that happened while the tap was off went to the app.
            consumedButtons = consumedButtons.filter {
                MouseButtonShortcutSupport.isPressed($0, pressedButtons: NSEvent.pressedMouseButtons)
            }
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        let button = event.getIntegerValueField(.mouseEventButtonNumber)

        if MouseModifierClickSupport.isButtonDown(type) {
            guard !MouseButtonShortcutService.isCaptureActive,
                  let action = MouseModifierClickSupport.action(
                    button: button, flags: event.flags, preferences: preferences),
                  !MouseAppExceptions.shared.excludesActionTarget(.buttonShortcuts, at: event.location)
            else { return Unmanaged.passUnretained(event) }
            consumedButtons.insert(button)
            DispatchQueue.main.async { Self.perform(action) }
            return nil
        }
        guard consumedButtons.contains(button) else { return Unmanaged.passUnretained(event) }
        if MouseModifierClickSupport.isButtonUp(type) { consumedButtons.remove(button) }
        return nil
    }

    static func perform(_ action: MouseModifierClickAction) {
        switch action {
        case .none:
            return
        case .apps:
            guard let url = MouseModifierClickSupport.appsLauncherURL() else { return }
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        case .missionControl:
            NSWorkspace.shared.openApplication(at: MouseModifierClickSupport.missionControlURL,
                                               configuration: NSWorkspace.OpenConfiguration())
        case .appExpose:
            if let shortcut = SpaceWindowBridge.overviewShortcut(.appExpose) {
                SpaceWindowBridge.pressSpaceShortcut(shortcut)
            }
        }
    }
}
