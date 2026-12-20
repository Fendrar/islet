// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// AppKit owns tracking, keyboard input and accessibility; the cell only
/// draws the larger filled track used by the notch's level controls. The same
/// control carries the playback position, so every bar in the panel matches.
/// A vertical one is a fader filling from the bottom; the orientation is set
/// outright because AppKit fixes it from the frame it first sees, which under
/// SwiftUI is empty.
struct NotchLevelSlider: NSViewRepresentable {
    @Binding var value: Double
    let label: String
    var range: ClosedRange<Double> = 0...1
    var tint: Color = .white
    var vertical = false
    /// A slimmer drawing can retain the native control's full hit area.
    var trackThickness: CGFloat?
    /// A value worth a tick on the track, such as unity on a fader that boosts.
    var marker: Double?
    var valueLabel: String?
    /// A level moved from outside, by a key, eases to its new place; the
    /// playback position and a drag follow at once.
    var easesChanges = false
    /// A scroll over the bar moves the level; the playback position is not
    /// scrolled, since each step would seek.
    var scrollable = true
    /// A round knob at the end of the level, something to take hold of.
    var knob = false
    /// The knob is Liquid Glass, as the personal island's controls are.
    var glassKnob = false
    /// The knob shows only while the pointer is over the bar or holds it, so
    /// the playback position reads as a plain bar at rest. Its room at the
    /// ends is kept either way, and the bar never changes length under it.
    var knobOnHover = false
    /// Drawn past the marker instead of the tint, for a level that boosts.
    var boostTint: Color?
    var onEditingChanged: ((Bool) -> Void)?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSSlider, context: Context) -> CGSize? {
        vertical ? CGSize(width: proposal.width ?? 28, height: proposal.height ?? 180)
            : CGSize(width: proposal.width ?? 180, height: proposal.height ?? 28)
    }

    func makeNSView(context: Context) -> NSSlider {
        let slider = NotchLevelControl()
        let cell = NotchLevelCell()
        slider.trackingChanged = { [weak coordinator = context.coordinator] editing in
            coordinator?.trackingChanged(editing)
        }
        cell.trackingChanged = { [weak coordinator = context.coordinator] editing in
            coordinator?.trackingChanged(editing)
        }
        slider.cell = cell
        slider.isVertical = vertical
        slider.minValue = 0
        slider.maxValue = 1
        slider.isContinuous = true
        slider.altIncrementValue = 0.01
        slider.target = context.coordinator
        slider.action = #selector(Coordinator.changed(_:))
        slider.setAccessibilityLabel(label)
        context.coordinator.slider = slider
        return slider
    }

    static func dismantleNSView(_ slider: NSSlider, coordinator: Coordinator) {
        (slider as? NotchLevelControl)?.cancelScroll()
        coordinator.stopEasing()
    }

    func updateNSView(_ slider: NSSlider, context: Context) {
        context.coordinator.parent = self
        let lower = range.lowerBound
        let upper = max(lower, range.upperBound)
        if slider.minValue != lower { slider.minValue = lower }
        if slider.maxValue != upper { slider.maxValue = upper }
        if slider.isVertical != vertical { slider.isVertical = vertical }
        (slider as? NotchLevelControl)?.scrollable = scrollable
        (slider.cell as? NotchLevelCell)?.fill = NSColor(tint)
        (slider.cell as? NotchLevelCell)?.boostFill = boostTint.map(NSColor.init)
        (slider.cell as? NotchLevelCell)?.showsKnob = knob
        (slider as? NotchLevelControl)?.usesGlassKnob = knob && glassKnob
        (slider as? NotchLevelControl)?.knobOnHover = knob && knobOnHover
        (slider.cell as? NotchLevelCell)?.marker = marker
        (slider.cell as? NotchLevelCell)?.trackThickness = trackThickness
        let bounded = value.isFinite ? min(upper, max(lower, value)) : lower
        if slider.doubleValue != bounded {
            let cell = slider.cell as? NotchLevelCell
            let drawn = cell?.drawnValue ?? slider.doubleValue
            slider.doubleValue = bounded
            // A slider not yet on screen starts at its level rather than
            // filling up from empty each time the page opens.
            if NotchSliderEasing.eases(enabled: easesChanges,
                                       onScreen: slider.window?.occlusionState.contains(.visible) == true,
                                       reduceMotion: context.environment.accessibilityReduceMotion,
                                       tracking: cell?.isTracking != false) {
                context.coordinator.ease(from: drawn, to: bounded)
            } else {
                context.coordinator.stopEasing()
            }
        }
        slider.isEnabled = context.environment.isEnabled
        if !scrollable || !slider.isEnabled { (slider as? NotchLevelControl)?.cancelScroll() }
        let span = upper - lower
        slider.setAccessibilityValueDescription(
            valueLabel ?? "\(Int((span > 0 ? (bounded - lower) / span * 100 : 0).rounded()))%")
        slider.setAccessibilityLabel(label)
    }

    final class Coordinator: NSObject {
        var parent: NotchLevelSlider
        weak var slider: NSSlider?
        private var editing = NotchSliderEditing()
        private var easing: NotchSliderEasing?
        private var timer: Timer?
        init(_ parent: NotchLevelSlider) { self.parent = parent }
        func trackingChanged(_ value: Bool) {
            if value { stopEasing() }
            editing.trackingChanged(value, onEditingChanged: parent.onEditingChanged)
        }

        func ease(from: Double, to: Double) {
            easing = NotchSliderEasing(from: from, to: to, start: CACurrentMediaTime())
            (slider?.cell as? NotchLevelCell)?.drawnValue = from
            guard timer == nil else { return }
            let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.tick() }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }

        func stopEasing() {
            timer?.invalidate()
            timer = nil
            easing = nil
            guard let slider, let cell = slider.cell as? NotchLevelCell, cell.drawnValue != nil else { return }
            cell.drawnValue = nil
            slider.needsDisplay = true
        }

        private func tick() {
            guard let easing, let slider, let cell = slider.cell as? NotchLevelCell else { return stopEasing() }
            let step = easing.value(at: CACurrentMediaTime())
            guard !step.done else { return stopEasing() }
            cell.drawnValue = step.value
            slider.needsDisplay = true
        }
        @objc func changed(_ sender: NSSlider) {
            stopEasing()
            editing.valueChanged({ parent.value = sender.doubleValue }, onEditingChanged: parent.onEditingChanged)
        }
    }
}

private final class NotchLevelControl: NSSlider, SliderScrollTarget {
    var scrollable = true
    /// The knob is a Liquid Glass capsule instead of a drawn dot.
    var usesGlassKnob = false {
        didSet {
            guard usesGlassKnob != oldValue else { return }
            if !usesGlassKnob {
                glassKnob?.removeFromSuperview()
                glassKnobFace?.removeFromSuperview()
                glassKnob = nil
                glassKnobFace = nil
            }
            needsDisplay = true
        }
    }
    private var glassKnob: NSView?
    /// The knob's solid white face at rest, over the glass.
    private var glassKnobFace: NSView?
    private var glassKnobHeld = false
    private var glassKnobAlpha: CGFloat = 0
    private var glassKnobFaceAlpha: CGFloat = 0
    /// The knob waits for the pointer; see NotchLevelSlider.knobOnHover.
    var knobOnHover = false { didSet { if knobOnHover != oldValue { needsDisplay = true } } }
    /// The pointer is over the bar.
    private(set) var hovering = false {
        didSet { if hovering != oldValue, knobOnHover { needsDisplay = true } }
    }
    private var hoverArea: NSTrackingArea?

    /// The island's panel is never the key window, so the area answers
    /// whichever app is active.
    private func installHoverArea() {
        guard hoverArea == nil else { return }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        installHoverArea()
    }

    // The area is this control's own, so its events stop here.
    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }

    /// Where the pointer is once a drag lets go: it may have left the bar
    /// while AppKit tracked it.
    private func refreshHover() {
        guard let window else { hovering = false; return }
        hovering = bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
    }

    /// Puts the glass knob where the cell would have drawn the dot. At rest
    /// it is solid white, as the system's sliders are, with nothing showing
    /// through it; held, the white gives way to the glass lens it grows into.
    /// Where it waits for the pointer it fades in and out.
    func placeGlassKnob(center: NSPoint, diameter: CGFloat, held: Bool, shown: Bool = true, enabled: Bool) {
#if compiler(>=6.2)
        guard #available(macOS 26, *) else { return }
        let alpha: CGFloat = shown ? (enabled ? 1 : 0.45) : 0
        let faceAlpha: CGFloat = held ? 0 : alpha
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let view: NSGlassEffectView
        let face: NSView
        if let existing = glassKnob as? NSGlassEffectView, let existingFace = glassKnobFace {
            view = existing
            face = existingFace
        } else {
            glassKnob?.removeFromSuperview()
            glassKnobFace?.removeFromSuperview()
            view = NSGlassEffectView()
            view.alphaValue = alpha
            face = NSView()
            face.wantsLayer = true
            face.layer?.backgroundColor = NSColor.white.cgColor
            face.layer?.shadowColor = NSColor.black.cgColor
            face.layer?.shadowOpacity = 0.3
            face.layer?.shadowRadius = 1.5
            face.layer?.shadowOffset = .zero
            face.alphaValue = faceAlpha
            glassKnobAlpha = alpha
            glassKnobFaceAlpha = faceAlpha
            addSubview(view)
            addSubview(face)
            glassKnob = view
            glassKnobFace = face
        }
        // The face keeps the resting size and fades where it is while the
        // lens grows around it.
        let restHeight = diameter * 1.05
        let restWidth = restHeight * 1.6
        face.frame = NSRect(x: center.x - restWidth / 2, y: center.y - restHeight / 2,
                            width: restWidth, height: restHeight)
        face.layer?.cornerRadius = restHeight / 2
        let height = held ? diameter * 1.45 : restHeight
        let width = held ? height * 1.5 : restWidth
        let frame = NSRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height)
        view.tintColor = NSColor.white.withAlphaComponent(held ? 0.06 : 0.7)
        if alpha != glassKnobAlpha || faceAlpha != glassKnobFaceAlpha {
            glassKnobAlpha = alpha
            glassKnobFaceAlpha = faceAlpha
            if reduceMotion {
                view.alphaValue = alpha
                face.alphaValue = faceAlpha
            } else {
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.15
                    view.animator().alphaValue = alpha
                    face.animator().alphaValue = faceAlpha
                }
            }
        }
        if held != glassKnobHeld, !reduceMotion {
            glassKnobHeld = held
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.2
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                view.animator().frame = frame
                view.animator().cornerRadius = height / 2
            }
        } else if view.frame != frame {
            glassKnobHeld = held
            view.frame = frame
            view.cornerRadius = height / 2
        }
#endif
    }
    var acceptsSliderScroll: Bool { scrollable && isEnabled }
    var trackingChanged: ((Bool) -> Void)?
    private(set) var trackingMouse = false
    private var scroll = SliderScroll()
    private var scrolling = false
    private var pendingScrollEvents: [NSEvent] = []

    func cancelScroll() {
        finishScrollEditing()
        scroll = SliderScroll()
        pendingScrollEvents.removeAll()
    }

    private func finishScrollEditing() {
        guard scrolling else { return }
        scrolling = false
        trackingChanged?(false)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            cancelScroll()
            hovering = false
        } else {
            installHoverArea()
        }
    }

    override func mouseDown(with event: NSEvent) {
        cancelScroll()
        guard isEnabled else { return }
        // AppKit can send its final action after the cell stops tracking.
        // Keep that action inside the same edit as the rest of this click.
        trackingMouse = true
        trackingChanged?(true)
        defer {
            trackingMouse = false
            trackingChanged?(false)
        }
        super.mouseDown(with: event)
        if knobOnHover { refreshHover() }
    }

    override func scrollWheel(with event: NSEvent) {
        guard acceptsSliderScroll, maxValue >= minValue else {
            cancelScroll()
            return SliderScroll.pass(event, from: self)
        }
        if scroll.verticalOnly != isVertical {
            cancelScroll()
            scroll.verticalOnly = isVertical
        }
        if event.phase.contains(.began) {
            finishScrollEditing()
            pendingScrollEvents.removeAll(keepingCapacity: true)
            scrolling = true
            trackingChanged?(true)
        }
        defer {
            if !event.phase.intersection([.ended, .cancelled]).isEmpty
                || !event.momentumPhase.isEmpty || event.phase.isEmpty {
                finishScrollEditing()
            }
        }
        let outcome = scroll.handle(event, current: doubleValue, range: minValue...maxValue)
        if scroll.isChoosingAxis {
            if event.phase.contains(.began) || event.scrollingDeltaX != 0 || event.scrollingDeltaY != 0 {
                pendingScrollEvents.append(event)
            }
            return
        }
        // The strip gets the original begin and small deltas in order, even
        // when the deciding event only moves up.
        let pending = pendingScrollEvents
        pendingScrollEvents.removeAll()
        switch outcome {
        case .pass: SliderScroll.pass(event, from: self, after: pending)
        case .hold: break
        case .move(let value):
            guard value != doubleValue else { return }
            doubleValue = value
            sendAction(action, to: target)
        }
    }
}

private final class NotchLevelCell: NSSliderCell {
    var fill: NSColor = .white
    var boostFill: NSColor?
    var showsKnob = false { didSet { if showsKnob != oldValue { controlView?.needsDisplay = true } } }
    var marker: Double?
    var trackThickness: CGFloat?
    var trackingChanged: ((Bool) -> Void)?
    /// Where the bar is drawn while it eases to the slider's value.
    var drawnValue: Double?
    private(set) var isTracking = false
    private var isFader: Bool { isVertical }

    /// Whether the knob is drawn now: always, or where it waits for the
    /// pointer, while the pointer is over the bar or holds it.
    var knobShown: Bool {
        guard showsKnob else { return false }
        guard let control = controlView as? NotchLevelControl, control.knobOnHover else { return true }
        return control.hovering || isTracking
    }

    static let knobDiameter: CGFloat = 13

    /// The knob fits across the control and grows a little while it is held.
    /// The bar's ends keep the resting size, so a held knob stays under the pointer.
    private func knobDiameter(in bounds: NSRect, held: Bool = false) -> CGFloat {
        let across = isFader ? bounds.width : bounds.height
        return max(0, min(Self.knobDiameter + (held ? 2 : 0), across - 2))
    }

    override func barRect(flipped: Bool) -> NSRect {
        let bounds = controlView?.bounds ?? .zero
        // A knob's centre runs the whole bar, so the bar stops half a knob
        // short of each end and the knob never leaves the control.
        let ends = showsKnob ? knobDiameter(in: bounds) / 2 + 1 : 1
        if let trackThickness {
            return isFader
                ? bounds.insetBy(dx: max(1, (bounds.width - trackThickness) / 2), dy: ends)
                : bounds.insetBy(dx: ends, dy: max(1, (bounds.height - trackThickness) / 2))
        }
        // Proportional so the same control reads as a chunky level bar and as
        // a slim playback position without a second cell.
        return isFader
            ? bounds.insetBy(dx: max(1, bounds.width * 0.11), dy: 1)
            : bounds.insetBy(dx: 1, dy: max(1, bounds.height * 0.11))
    }

    override func startTracking(at startPoint: NSPoint, in controlView: NSView) -> Bool {
        let started = super.startTracking(at: startPoint, in: controlView)
        if started {
            isTracking = true
            if showsKnob { controlView.needsDisplay = true }
            if (controlView as? NotchLevelControl)?.trackingMouse != true {
                trackingChanged?(true)
            }
        }
        return started
    }

    override func stopTracking(last lastPoint: NSPoint, current stopPoint: NSPoint,
                               in controlView: NSView, mouseIsUp flag: Bool) {
        super.stopTracking(last: lastPoint, current: stopPoint, in: controlView, mouseIsUp: flag)
        isTracking = false
        if showsKnob { controlView.needsDisplay = true }
        if (controlView as? NotchLevelControl)?.trackingMouse != true {
            trackingChanged?(false)
        }
    }

    override func drawBar(inside rect: NSRect, flipped: Bool) {
        let track = barRect(flipped: flipped)
        guard track.width > 0, track.height > 0 else { return }
        let radius = min(track.width, track.height) / 2
        let outline = NSBezierPath(roundedRect: track, xRadius: radius, yRadius: radius)
        NSGraphicsContext.saveGraphicsState()
        outline.addClip()
        NSColor.white.withAlphaComponent(0.14).setFill()
        track.fill()
        let span = maxValue - minValue
        let fraction = span > 0 ? min(1, max(0, ((drawnValue ?? doubleValue) - minValue) / span)) : 0
        let opacity: CGFloat = isEnabled ? 0.92 : 0.3
        // A boost past the marker reads apart from the level under it.
        let boostStart: Double? = {
            guard boostFill != nil, let marker, span > 0, marker > minValue, marker < maxValue else { return nil }
            let start = (marker - minValue) / span
            return fraction > start ? start : nil
        }()
        fill.withAlphaComponent(opacity).setFill()
        if isFader {
            let height = track.height * fraction
            NSRect(x: track.minX, y: flipped ? track.maxY - height : track.minY, width: track.width, height: height).fill()
        } else {
            let filled = track.width * (boostStart ?? fraction)
            NSRect(x: track.minX, y: track.minY, width: filled, height: track.height).fill()
            if let boostStart, let boostFill {
                boostFill.withAlphaComponent(opacity).setFill()
                NSRect(x: track.minX + filled, y: track.minY,
                       width: track.width * (fraction - boostStart), height: track.height).fill()
            }
        }
        if let marker, span > 0, marker > minValue, marker < maxValue {
            let position = (marker - minValue) / span
            NSColor.white.withAlphaComponent(0.45).setFill()
            if isFader {
                let y = flipped ? track.maxY - track.height * position : track.minY + track.height * position
                NSRect(x: track.minX, y: y - 0.5, width: track.width, height: 1).fill()
            } else {
                NSRect(x: track.minX + track.width * position - 0.5, y: track.minY, width: 1, height: track.height).fill()
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        if showsKnob {
            if let control = controlView as? NotchLevelControl, control.usesGlassKnob {
                let diameter = knobDiameter(in: control.bounds)
                control.placeGlassKnob(center: knobCenter(on: track, fraction: fraction, flipped: flipped),
                                       diameter: diameter, held: isTracking, shown: knobShown, enabled: isEnabled)
            } else if knobShown {
                drawRoundKnob(on: track, fraction: fraction, flipped: flipped)
            }
        }
    }

    private func knobCenter(on track: NSRect, fraction: Double, flipped: Bool) -> NSPoint {
        isFader
            ? NSPoint(x: track.midX, y: flipped ? track.maxY - track.height * fraction : track.minY + track.height * fraction)
            : NSPoint(x: track.minX + track.width * fraction, y: track.midY)
    }

    private func drawRoundKnob(on track: NSRect, fraction: Double, flipped: Bool) {
        let diameter = knobDiameter(in: controlView?.bounds ?? track, held: isTracking)
        guard diameter > 0 else { return }
        let center = knobCenter(on: track, fraction: fraction, flipped: flipped)
        let knob = NSRect(x: center.x - diameter / 2, y: center.y - diameter / 2, width: diameter, height: diameter)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.4)
        shadow.shadowBlurRadius = 2
        shadow.shadowOffset = NSSize(width: 0, height: flipped ? 0.5 : -0.5)
        shadow.set()
        NSColor.white.withAlphaComponent(isEnabled ? 1 : 0.45).setFill()
        NSBezierPath(ovalIn: knob).fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    override func drawKnob(_ knobRect: NSRect) {}

    /// The knob is never drawn, so it has no length either. AppKit then maps
    /// the pointer across the whole track, as the fill is drawn, rather than
    /// along a run shortened by half a hidden knob at each end, which left the
    /// fill behind the pointer near the start and ahead of it near the end.
    override func knobRect(flipped: Bool) -> NSRect {
        let knob = super.knobRect(flipped: flipped)
        return isFader ? NSRect(x: knob.minX, y: knob.midY, width: knob.width, height: 0)
            : NSRect(x: knob.midX, y: knob.minY, width: 0, height: knob.height)
    }
}
