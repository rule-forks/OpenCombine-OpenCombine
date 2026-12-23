import Foundation

#if canImport(CoreFoundation)
    import CoreFoundation
#endif

internal struct Timer {

    #if canImport(Darwin)
        fileprivate typealias UnderlyingTimer = CFRunLoopTimer?
    #else
        fileprivate typealias UnderlyingTimer = Foundation.Timer
    #endif

    fileprivate let underlyingTimer: UnderlyingTimer

    private init(underlyingTimer: UnderlyingTimer) {
        self.underlyingTimer = underlyingTimer
    }

    internal init(
        fire date: Date,
        interval: TimeInterval,
        repeats: Bool,
        block: @escaping (Timer) -> Void
    ) {
        #if canImport(Darwin)
            underlyingTimer = CFRunLoopTimerCreateWithHandler(
                nil,
                date.timeIntervalSinceReferenceDate,
                interval,
                0,
                0,
                { block(Timer(underlyingTimer: $0)) }
            )
        #else
            nonisolated(unsafe) let block = block
            underlyingTimer = UnderlyingTimer(
                fire: date,
                interval: interval,
                repeats: repeats,
                block: { unsafe block(Timer(underlyingTimer: $0)) }
            )
        #endif
    }

    internal init(
        timeInterval: TimeInterval,
        repeats: Bool,
        block: @escaping (Timer) -> Void
    ) {
        self.init(
            fire: Date() + timeInterval,
            interval: timeInterval,
            repeats: repeats,
            block: block
        )
    }

    #if canImport(CoreFoundation)
        fileprivate func getCFRunLoopTimer() -> CFRunLoopTimer? {
            #if canImport(Darwin)
                return underlyingTimer
            #elseif swift(<5.2)

                let firstFieldOffset = MemoryLayout<Int>.size * 2

                return
                    Unmanaged
                    .passUnretained(underlyingTimer)
                    .toOpaque()
                    .load(
                        fromByteOffset: firstFieldOffset,
                        as: CFRunLoopTimer?.self
                    )
            #else
                fatalError("unreachable")
            #endif
        }
    #endif
}

extension RunLoop {
    internal func add(_ timer: Timer, forMode mode: RunLoop.Mode) {
        #if canImport(Darwin) || swift(<5.2)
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

extension Timer {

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
