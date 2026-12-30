// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import IOKit
import IOKit.hid
import IOKit.hidsystem

/// Personal build: applies `KeyRemapSupport`. The key rules are written to
/// each keyboard's own mapping table, as hidutil does, again whenever a
/// keyboard appears, the Mac wakes or System Settings (where Modifier Keys
/// changes the system's own table) is left, and taken back out on quit.
/// The quarter steps come from one event tap at the HID level, ahead of the
/// island's and the brightness feature's own, so both see Option and Shift.
final class KeyRemapService {
    static let shared = KeyRemapService()

    private var rules: [KeyRemapSupport.Rule] = []
    /// From the first sync until quit, every keyboard's table says what the
    /// rules say, and Modifier Keys' changes are undone, even with no rules.
    private var active = false
    private var notifyPort: IONotificationPortRef?
    private var iterators: [io_iterator_t] = []
    private var observers: [NSObjectProtocol] = []
    private var pendingApply: [DispatchWorkItem] = []
    /// Looks for Karabiner to quit, only while it runs and keys are to be mapped.
    private var karabinerWatch: Timer?
    private var tap: CFMachPort?
    private var tapSource: CFRunLoopSource?
    /// Function keys whose press became a quarter step; their release goes too.
    private var takenFunctionKeys = Set<Int64>()

    func syncWithPreferences() {
        guard KeyRemapSupport.isAvailable else { return }
        active = true
        let defaults = UserDefaults.standard
        KeyRemapSupport.migrate(defaults)
        // Normal mode leaves every key as printed: no rules, the same as an empty list.
        let normal = InputDefaultsSupport.isOn
        rules = normal ? [] : KeyRemapSupport.rules(defaults)
        applyMappings()
        watchKeyboards()
        if !normal, defaults.object(forKey: KeyRemapSupport.optionFineStepsKey) as? Bool ?? true { startTap() } else { stopTap() }
    }

    /// Quitting takes the swaps back out, so the keyboard is plain again.
    func stop() {
        guard KeyRemapSupport.isAvailable else { return }
        active = false
        applyMappings()
        stopWatching()
        stopTap()
    }

    /// Karabiner holds every keyboard while it runs, so nothing written to
    /// them shows until it quits.
    static var karabinerIsRunning: Bool {
        var pids = [pid_t](repeating: 0, count: 4096)
        let count = proc_listallpids(&pids, Int32(MemoryLayout<pid_t>.stride * pids.count))
        guard count > 0 else { return false }
        var name = [CChar](repeating: 0, count: 64)
        for pid in pids.prefix(Int(count)) where pid > 0 {
            name.withUnsafeMutableBufferPointer { buffer in
                buffer.initialize(repeating: 0)
                _ = proc_name(pid, buffer.baseAddress, UInt32(buffer.count))
            }
            if String(cString: name).hasPrefix("Karabiner-Core") { return true }
        }
        return false
    }

    // MARK: Key mapping

    /// While Karabiner runs it already makes these changes, and a second
    /// swap under it would undo the first, so nothing is written until it
    /// quits. A few seconds after that the keys are mapped here.
    private func applyMappings() {
        let karabiner = active && Self.karabinerIsRunning
        if karabiner, karabinerWatch == nil {
            karabinerWatch = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
                guard let self, !Self.karabinerIsRunning else { return }
                self.karabinerWatch?.invalidate()
                self.karabinerWatch = nil
                self.applyMappings()
            }
        } else if !karabiner {
            karabinerWatch?.invalidate()
            karabinerWatch = nil
        }
        let writes = active && !karabiner
        let client = IOHIDEventSystemClientCreateSimpleClient(kCFAllocatorDefault)
        defer { withExtendedLifetime(client) {} }
        guard let services = IOHIDEventSystemClientCopyServices(client) as? [IOHIDServiceClient] else { return }
        let property = "UserKeyMapping" as CFString
        for service in services {
            // A mouse with keyboard buttons also conforms to Keyboard; the
            // primary usage says what the device is.
            guard let page = IOHIDServiceClientCopyProperty(service, kIOHIDPrimaryUsagePageKey as CFString) as? NSNumber,
                  let usage = IOHIDServiceClientCopyProperty(service, kIOHIDPrimaryUsageKey as CFString) as? NSNumber,
                  page.uint32Value == UInt32(kHIDPage_GenericDesktop),
                  usage.uint32Value == UInt32(kHIDUsage_GD_Keyboard) else { continue }
            let product = IOHIDServiceClientCopyProperty(service, kIOHIDProductKey as CFString) as? String
            guard !KeyRemapSupport.isVirtualKeyboard(product: product) else { continue }
            let existing = KeyRemapSupport.mappings(from: IOHIDServiceClientCopyProperty(service, property))
            let wanted = writes
                ? KeyRemapSupport.merged(existing: existing, rules: rules, system: Self.systemMappings(of: service))
                : KeyRemapSupport.cleared(existing)
            // Writing a table lets go of any key held, so an equal one is left alone.
            guard !KeyRemapSupport.sameTable(wanted, existing) else { continue }
            _ = IOHIDServiceClientSetProperty(service, property, KeyRemapSupport.table(wanted) as CFArray)
        }
    }

    /// The table the system's own Modifier Keys setting gave a keyboard. It
    /// sits among the keyboard's service properties, which the event system's
    /// client does not hand out, so it is read from the registry.
    private static func systemMappings(of service: IOHIDServiceClient) -> [KeyRemapSupport.Mapping] {
        guard let id = (IOHIDServiceClientGetRegistryID(service) as? NSNumber)?.uint64Value else { return [] }
        let entry = IOServiceGetMatchingService(kIOMainPortDefault, IORegistryEntryIDMatching(id))
        guard entry != 0 else { return [] }
        defer { IOObjectRelease(entry) }
        let properties = IORegistryEntryCreateCFProperty(entry, "HIDEventServiceProperties" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? [String: Any]
        return KeyRemapSupport.mappings(from: properties?["HIDKeyboardModifierMappingPairs"])
    }

    /// A keyboard that connects, or comes back after sleep, starts with an
    /// empty table. The system lists it a moment after it appears.
    private func scheduleApply() {
        pendingApply.forEach { $0.cancel() }
        pendingApply = [0.6, 2.5].map { delay in
            let work = DispatchWorkItem { [weak self] in self?.applyMappings() }
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
            return work
        }
    }

    private func watchKeyboards() {
        guard notifyPort == nil, let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        notifyPort = port
        IONotificationPortSetDispatchQueue(port, .main)
        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOServiceMatchingCallback = { context, iterator in
            KeyRemapService.drain(iterator)
            guard let context else { return }
            Unmanaged<KeyRemapService>.fromOpaque(context).takeUnretainedValue().scheduleApply()
        }
        for className in ["IOHIDDevice", "IOHIDEventService"] {
            var iterator: io_iterator_t = 0
            guard IOServiceAddMatchingNotification(port, kIOFirstMatchNotification, IOServiceMatching(className),
                                                   callback, context, &iterator) == KERN_SUCCESS else { continue }
            // The first pass lists what is already there and arms the notice.
            Self.drain(iterator)
            iterators.append(iterator)
        }
        let center = NSWorkspace.shared.notificationCenter
        observers.append(center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.scheduleApply()
        })
        // A change in Modifier Keys rewrites the system's table at once; it is
        // read again when System Settings goes to the back or quits.
        for name in [NSWorkspace.didDeactivateApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                guard app?.bundleIdentifier == "com.apple.systempreferences" else { return }
                self?.scheduleApply()
            })
        }
    }

    private func stopWatching() {
        pendingApply.forEach { $0.cancel() }
        pendingApply = []
        iterators.forEach { IOObjectRelease($0) }
        iterators = []
        if let notifyPort { IONotificationPortDestroy(notifyPort) }
        notifyPort = nil
        observers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        observers = []
    }

    private static func drain(_ iterator: io_iterator_t) {
        while case let object = IOIteratorNext(iterator), object != 0 { IOObjectRelease(object) }
    }

    // MARK: Quarter steps

    private func startTap() {
        guard tap == nil else { return }
        let keyDown = CGEventMask(1 << CGEventType.keyDown.rawValue)
        let keyUp = CGEventMask(1 << CGEventType.keyUp.rawValue)
        let systemDefined = CGEventMask(1 << UInt64(CleaningSystemKeyEvent.systemDefinedEventTypeRawValue))
        // Served off the main thread (MainHandledTap), so a busy main thread
        // never holds every key on the Mac behind this tap.
        guard let created = MainHandledTap.create(
            tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: keyDown | keyUp | systemDefined,
            callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                return Unmanaged<KeyRemapService>.fromOpaque(context).takeUnretainedValue()
                    .handle(type: type, event: event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        tap = created
        tapSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, created, 0)
        MainHandledTap.serve(tapSource)
        CGEvent.tapEnable(tap: created, enable: true)
    }

    private func stopTap() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        MainHandledTap.retire(tap, source: tapSource)
        tap = nil
        tapSource = nil
        takenFunctionKeys.removeAll()
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // A key released while the tap was off, or while the main thread
            // was too busy to take it, already went to the app.
            takenFunctionKeys.removeAll()
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        guard event.getIntegerValueField(.eventSourceUserData) != KeyRemapSupport.postedMarker else {
            return Unmanaged.passUnretained(event)
        }
        switch type {
        case .keyDown, .keyUp:
            let code = event.getIntegerValueField(.keyboardEventKeycode)
            guard let key = KeyRemapSupport.mediaKey(functionKeyCode: code) else { return Unmanaged.passUnretained(event) }
            if type == .keyUp {
                return takenFunctionKeys.remove(code) != nil ? nil : Unmanaged.passUnretained(event)
            }
            guard event.flags.contains(.maskAlternate),
                  event.flags.isDisjoint(with: [.maskCommand, .maskControl]) else {
                return Unmanaged.passUnretained(event)
            }
            takenFunctionKeys.insert(code)
            Self.postQuarterStep(key)
            return nil
        default:
            guard type.rawValue == CleaningSystemKeyEvent.systemDefinedEventTypeRawValue,
                  let nsEvent = NSEvent(cgEvent: event),
                  KeyRemapSupport.auxiliaryPress(subtype: Int(nsEvent.subtype.rawValue), data1: nsEvent.data1) != nil,
                  KeyRemapSupport.takesQuarterStep(event.flags) else { return Unmanaged.passUnretained(event) }
            // The press goes on with Shift added: the island, the brightness
            // feature and the system all read Option and Shift as a quarter step.
            event.flags.formUnion(.maskShift)
            return Unmanaged.passUnretained(event)
        }
    }

    /// A function key has no auxiliary press to amend, so one is sent, down
    /// and up, with Option and Shift. The other taps handle it as a real one.
    private static func postQuarterStep(_ key: KeyRemapSupport.MediaKey) {
        let flags = NSEvent.ModifierFlags([.option, .shift])
        for state in [0x0A, 0x0B] {
            guard let event = NSEvent.otherEvent(
                with: .systemDefined, location: .zero,
                modifierFlags: NSEvent.ModifierFlags(rawValue: flags.rawValue | UInt(state << 8)),
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil,
                subtype: 8, data1: Int(key.rawValue) << 16 | state << 8, data2: -1)?.cgEvent else { continue }
            event.setIntegerValueField(.eventSourceUserData, value: KeyRemapSupport.postedMarker)
            event.post(tap: .cghidEventTap)
        }
    }
}
