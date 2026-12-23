public import Foundation
public import OpenCombine

#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension Foundation.Timer.OCombine {
    @safe
    public final class TimerPublisher: ConnectablePublisher {
        public let interval: TimeInterval
        public let tolerance: TimeInterval?
        public let runLoop: RunLoop
        public let mode: RunLoop.Mode
        public let options: RunLoop.OCombine.SchedulerOptions?

        private var sides = [CombineIdentifier: Side]()

        private let lock = unsafe UnfairLock.allocate()

        public init(
            interval: TimeInterval,
            tolerance: TimeInterval? = nil,
            runLoop: RunLoop,
            mode: RunLoop.Mode,
            options: RunLoop.OCombine.SchedulerOptions? = nil
        ) {
            self.interval = interval
            self.tolerance = tolerance
            self.runLoop = runLoop
            self.mode = mode
            self.options = options
        }

        deinit {
            unsafe lock.deallocate()
        }
    }
}

extension Foundation.Timer.OCombine.TimerPublisher {
    public typealias Output = Date
    public typealias Failure = Never

    public func receive<Downstream: Subscriber>(subscriber: Downstream)
    where Failure == Downstream.Failure, Output == Downstream.Input {
        let inner = Inner(parent: self, downstream: subscriber)
        unsafe lock.lock()
        sides[inner.combineIdentifier] = Side(inner)
        unsafe lock.unlock()
        subscriber.receive(subscription: inner)
    }

    public func connect() -> any Cancellable {
        // SAFETY: `fire` reads `sides` only under `lock`, and touches no other mutable state.
        nonisolated(unsafe) let fire = self.fire
        let timer = Foundation.Timer(timeInterval: interval, repeats: true, block: { unsafe fire($0) })
        timer.tolerance = tolerance ?? 0
        runLoop.add(timer, forMode: mode)
        return CancellableTimer(timer: timer, publisher: self)
    }

    private func fire(_ timer: Foundation.Timer) {
        unsafe lock.lock()
        let sides = self.sides
        unsafe lock.unlock()
        let now = Date()
        for side in sides.values {
            side.send(now)
        }
    }

    func disconnectAll() {
        unsafe lock.lock()
        sides = [:]
        unsafe lock.unlock()
    }

    func disconnect(_ innerID: CombineIdentifier) {
        unsafe lock.lock()
        sides[innerID] = nil
        unsafe lock.unlock()
    }
}
