import Foundation

#if canImport(CoreFoundation)
    import CoreFoundation
#endif

internal struct ScheduledTimer {
    fileprivate let underlyingTimer: UnderlyingTimer

    private init(underlyingTimer: UnderlyingTimer) {
        self.underlyingTimer = underlyingTimer
    }

    internal init(
        fire date: Date,
        interval: TimeInterval,
        repeats: Bool,
        block: @escaping (ScheduledTimer) -> Void
    ) {
        #if canImport(Darwin)
            underlyingTimer = CFRunLoopTimerCreateWithHandler(
                nil,
                date.timeIntervalSinceReferenceDate,
                interval,
                0,
                0,
                { block(ScheduledTimer(underlyingTimer: $0)) }
            )
        #else
            // SAFETY: only the one run loop that the timer is added to calls it; this initializer never does.
            nonisolated(unsafe) let block = block
            underlyingTimer = UnderlyingTimer(
                fire: date,
                interval: interval,
                repeats: repeats,
                block: { unsafe block(ScheduledTimer(underlyingTimer: $0)) }
            )
        #endif
    }

    internal init(
        timeInterval: TimeInterval,
        repeats: Bool,
        block: @escaping (ScheduledTimer) -> Void
    ) {
        self.init(
            fire: Date() + timeInterval,
            interval: timeInterval,
            repeats: repeats,
            block: block
        )
    }
}

extension ScheduledTimer {
    #if canImport(Darwin)
        fileprivate typealias UnderlyingTimer = CFRunLoopTimer?
    #else
        fileprivate typealias UnderlyingTimer = Timer
    #endif

    #if canImport(Darwin)
        fileprivate func getCFRunLoopTimer() -> CFRunLoopTimer? {
            return underlyingTimer
        }
    #endif
}

extension RunLoop {
    internal func add(_ timer: ScheduledTimer, forMode mode: RunLoop.Mode) {
        #if canImport(Darwin)
            CFRunLoopAddTimer(
                getCFRunLoop(),
                timer.getCFRunLoopTimer(),
                CFRunLoopMode(mode)
            )
        #else
            add(timer.underlyingTimer, forMode: mode)
        #endif
    }

    internal func performBlockPortably(_ block: @escaping () -> Void) {
        #if canImport(Darwin)
            CFRunLoopPerformBlock(getCFRunLoop(), CFRunLoopMode.defaultMode.rawValue, block)
        #else
            // SAFETY: handed to the run loop, which runs it once; this function never calls it.
            nonisolated(unsafe) let block = block
            perform { unsafe block() }
        #endif
    }
}

#if canImport(Darwin)
    extension CFRunLoopMode {
        fileprivate init(_ mode: RunLoop.Mode) {
            self.init(mode.rawValue as CFString)
        }
    }
#endif

extension ScheduledTimer {

    internal var tolerance: TimeInterval {
        get {
            #if canImport(Darwin)
                return CFRunLoopTimerGetTolerance(underlyingTimer)
            #else
                return underlyingTimer.tolerance
            #endif
        }
        nonmutating set {
            #if canImport(Darwin)
                CFRunLoopTimerSetTolerance(underlyingTimer, newValue)
            #else
                underlyingTimer.tolerance = newValue
            #endif
        }
    }

    internal func invalidate() {
        #if canImport(Darwin)
            CFRunLoopTimerInvalidate(underlyingTimer)
        #else
            underlyingTimer.invalidate()
        #endif
    }
}
