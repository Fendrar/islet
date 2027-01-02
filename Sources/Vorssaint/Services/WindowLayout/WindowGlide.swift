// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

/// Where a window is at each moment of its way to a new frame.
enum WindowGlidePath {
    static let duration: TimeInterval = 0.32

    /// Leaves from rest, is fastest a third of the way in and spends the rest
    /// slowing down, so the window neither jerks at the start nor stops short.
    static func progress(at elapsed: TimeInterval) -> Double {
        let time = min(max(elapsed / duration, 0), 1)
        let left = 1 - time
        return 1 - left * left * left * (1 + 3 * time)
    }

    /// The edges are rounded rather than the size, so one that both frames
    /// share stays still instead of trembling by a point.
    static func frame(from start: WindowLayoutFrame, to end: WindowLayoutFrame,
                      progress: Double) -> WindowLayoutFrame {
        guard progress < 1 else { return end }
        func between(_ from: CGFloat, _ to: CGFloat) -> CGFloat { (from + (to - from) * progress).rounded() }
        let left = between(start.origin.x, end.origin.x)
        let top = between(start.origin.y, end.origin.y)
        let right = between(start.origin.x + start.size.width, end.origin.x + end.size.width)
        let bottom = between(start.origin.y + start.size.height, end.origin.y + end.size.height)
        return WindowLayoutFrame(origin: CGPoint(x: left, y: top),
                                 size: CGSize(width: right - left, height: bottom - top))
    }
}

/// Moves another app's window in small steps, in time with its display.
/// macOS animates no window but the app's own, and each step waits for the
/// app that owns the window: they are taken off the main thread, and an app
/// slower than the display skips to the latest one, so a glide never runs
/// late. It stops just short of its destination, which the caller settles.
final class WindowGlide: NSObject {
    typealias Write = (_ frame: WindowLayoutFrame, _ previous: WindowLayoutFrame) -> Void

    let destination: WindowLayoutFrame
    private let start: WindowLayoutFrame
    /// Nil for a window of this app, which only the main thread may move.
    private let queue: DispatchQueue?
    private let write: Write
    private var completion: (() -> Void)?
    private var link: CADisplayLink?
    private var startedAt: CFTimeInterval?

    private let lock = NSLock()
    private var pending: WindowLayoutFrame?
    private var draining = false
    /// Touched only where the steps are written.
    private var written: WindowLayoutFrame

    init(from start: WindowLayoutFrame, to destination: WindowLayoutFrame, ownWindow: Bool,
         write: @escaping Write, completion: @escaping () -> Void) {
        self.start = start
        self.destination = destination
        self.write = write
        self.completion = completion
        written = start
        queue = ownWindow ? nil : DispatchQueue(label: "com.vorssaint.window-glide", qos: .userInteractive)
    }

    func begin(on screen: NSScreen) {
        let link = screen.displayLink(target: self, selector: #selector(step(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
        // A display that sleeps or goes away stops its link: the window still
        // has to arrive.
        DispatchQueue.main.asyncAfter(deadline: .now() + WindowGlidePath.duration + 0.4) { [weak self] in
            self?.arrive()
        }
    }

    /// Leaves the window where it is, with no step still on its way to it.
    func cancel() {
        completion = nil
        link?.invalidate()
        link = nil
        lock.lock()
        pending = nil
        lock.unlock()
        queue?.sync {}
    }

    @objc private func step(_ link: CADisplayLink) {
        let startedAt = startedAt ?? link.timestamp
        self.startedAt = startedAt
        let progress = WindowGlidePath.progress(at: link.targetTimestamp - startedAt)
        guard progress < 1 else { arrive(); return }
        take(WindowGlidePath.frame(from: start, to: destination, progress: progress))
    }

    private func take(_ frame: WindowLayoutFrame) {
        guard let queue else { apply(frame); return }
        lock.lock()
        pending = frame
        let alreadyDraining = draining
        draining = true
        lock.unlock()
        if !alreadyDraining { queue.async { self.drain() } }
    }

    private func drain() {
        while true {
            lock.lock()
            let next = pending
            pending = nil
            if next == nil { draining = false }
            lock.unlock()
            guard let next else { return }
            apply(next)
        }
    }

    private func apply(_ frame: WindowLayoutFrame) {
        guard frame != written else { return }
        write(frame, written)
        written = frame
    }

    /// Once: by the last step or, without a display to time it, by the clock.
    private func arrive() {
        guard link != nil else { return }
        link?.invalidate()
        link = nil
        let finish = { [self] in
            let completion = completion
            self.completion = nil
            completion?()
        }
        guard let queue else { finish(); return }
        queue.async { DispatchQueue.main.async(execute: finish) }
    }
}
