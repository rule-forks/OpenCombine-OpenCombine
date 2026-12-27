public import Dispatch
public import OpenCombine

extension DispatchQueue {

    public struct OCombine: Scheduler {
        public let queue: DispatchQueue

        public init(_ queue: DispatchQueue) {
            self.queue = queue
        }
    }

    public var ocombine: OCombine {
        return OCombine(self)
    }
}

private struct Unsent {
    var action: () -> Void
}

private struct Sent {
    var action: @Sendable () -> Void
}

@unsafe
private func sendable(_ action: @escaping () -> Void) -> @Sendable () -> Void {
    unsafe unsafeBitCast(Unsent(action: action), to: Sent.self).action
}

extension DispatchQueue.OCombine {
    public var minimumTolerance: SchedulerTimeType.Stride {
        return .nanoseconds(0)
    }

    public var now: SchedulerTimeType {
        return .init(.now())
    }

    public func schedule(
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) {
        let options = options ?? .init()
        // SAFETY: handed to the queue, which runs it once; this function never calls it.
        let action = unsafe sendable(action)
        queue.async(
            group: options.group,
            qos: options.qos,
            flags: options.flags,
            execute: action
        )
    }

    public func schedule(
        after date: SchedulerTimeType,
        tolerance: SchedulerTimeType.Stride,
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) {
        let options = options ?? .init()
        // SAFETY: handed to the queue, which runs it once; this function never calls it.
        let action = unsafe sendable(action)
        queue.asyncAfter(
            deadline: date.dispatchTime,
            qos: options.qos,
            flags: options.flags,
            execute: action
        )
    }

    public func schedule(
        after date: SchedulerTimeType,
        interval: SchedulerTimeType.Stride,
        tolerance: SchedulerTimeType.Stride,
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) -> any Cancellable {
        let options = options ?? .init()
        // SAFETY: only the timer source's event handler calls it, and a source never runs its handler
        // concurrently with itself; this function never calls it.
        let action = unsafe sendable(action)
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.setEventHandler(
            qos: options.qos,
            flags: options.flags,
            handler: action
        )
        timer.schedule(
            deadline: date.dispatchTime,
            repeating: interval.timeInterval,
            leeway: tolerance.timeInterval
        )
        timer.resume()
        return AnyCancellable(timer.cancel)
    }
}

#if !canImport(Combine)
    extension DispatchQueue: OpenCombine.Scheduler {

        public typealias SchedulerOptions = OCombine.SchedulerOptions

        public typealias SchedulerTimeType = OCombine.SchedulerTimeType

        public var minimumTolerance: OCombine.SchedulerTimeType.Stride {
            return ocombine.minimumTolerance
        }

        public var now: OCombine.SchedulerTimeType {
            return ocombine.now
        }

        public func schedule(
            options: OCombine.SchedulerOptions?,
            _ action: @escaping () -> Void
        ) {
            ocombine.schedule(options: options, action)
        }

        public func schedule(
            after date: OCombine.SchedulerTimeType,
            tolerance: OCombine.SchedulerTimeType.Stride,
            options: OCombine.SchedulerOptions?,
            _ action: @escaping () -> Void
        ) {
            ocombine.schedule(after: date, tolerance: tolerance, options: options, action)
        }

        public func schedule(
            after date: OCombine.SchedulerTimeType,
            interval: OCombine.SchedulerTimeType.Stride,
            tolerance: OCombine.SchedulerTimeType.Stride,
            options: OCombine.SchedulerOptions?,
            _ action: @escaping () -> Void
        ) -> any Cancellable {
            return ocombine.schedule(
                after: date,
                interval: interval,
                tolerance: tolerance,
                options: options,
                action
            )
        }
    }
#endif

func clampedIntProduct(_ lhs: Int64, _ rhs: Int64) -> Int64 {
    assert(rhs > 0, "multiplier must be positive")
    let (result, overflow) = lhs.multipliedReportingOverflow(by: rhs)
    if overflow {
        return lhs > 0 ? .max : .min
    }
    return result
}

extension DispatchTime {

    func polyfillDistance(to other: DispatchTime) -> DispatchTimeInterval {
        #if canImport(Darwin) && compiler(>=5.1)
            if #available(macOS 12.0, iOS 15.0, watchOS 8.0, tvOS 15.0, *) {
                return distance(to: other)
            }
        #endif
        let start = rawValue
        let end = other.rawValue
        guard end >= start else {
            let result = start &- end
            guard result > UInt64(Int.max) else {
                return .nanoseconds(-Int(result))
            }
            return .never
        }
        let result = end &- start
        guard result > UInt64(Int.max) else {
            return .nanoseconds(Int(result))
        }
        return .never
    }
}
