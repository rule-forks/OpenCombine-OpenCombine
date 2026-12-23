public import Foundation
public import OpenCombine

#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension OperationQueue {

    public struct OCombine: Scheduler {
        public let queue: OperationQueue

        public init(_ queue: OperationQueue) {
            self.queue = queue
        }

        public struct SchedulerTimeType: Strideable, Codable, Hashable {
            public var date: Date

            public init(_ date: Date) {
                self.date = date
            }

            public struct Stride: SchedulerTimeIntervalConvertible,
                Comparable,
                SignedNumeric,
                ExpressibleByFloatLiteral,
                Codable
            {
                public var magnitude: TimeInterval

                public init(integerLiteral value: TimeInterval) {
                    magnitude = value
                }

                public init(floatLiteral value: TimeInterval) {
                    magnitude = value
                }

                public init(_ timeInterval: TimeInterval) {
                    magnitude = timeInterval
                }

                public init?<Source: BinaryInteger>(exactly source: Source) {
                    guard let value = TimeInterval(exactly: source) else { return nil }
                    magnitude = value
                }
            }
        }

        public struct SchedulerOptions {
        }
    }

    public var ocombine: OCombine {
        return OCombine(self)
    }
}

extension OperationQueue.OCombine {
    public func schedule(
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) {
        // SAFETY: handed to one operation, which runs it once; this function never calls it.
        nonisolated(unsafe) let action = action
        let op = BlockOperation(block: { unsafe action() })
        queue.addOperation(op)
    }

    public func schedule(
        after date: SchedulerTimeType,
        tolerance: SchedulerTimeType.Stride,
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) {
        let op = DelayReadyOperation.once(action: action, after: date)
        queue.addOperation(op)
    }

    public func schedule(
        after date: SchedulerTimeType,
        interval: SchedulerTimeType.Stride,
        tolerance: SchedulerTimeType.Stride,
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) -> any Cancellable {
        let context = DelayReadyOperation.CancellationContext()
        let op = DelayReadyOperation.repeating(
            action: action,
            after: date,
            queue: queue,
            interval: interval,
            context: context
        )
        context.operation = op
        queue.addOperation(op)
        return AnyCancellable(context)
    }

    public var now: SchedulerTimeType {
        return .init(Date())
    }

    public var minimumTolerance: SchedulerTimeType.Stride {
        return .init(0.0)
    }
}

extension OperationQueue.OCombine.SchedulerTimeType {
    public func distance(to other: OperationQueue.OCombine.SchedulerTimeType) -> Stride {
        let absoluteSelf = date.timeIntervalSinceReferenceDate
        let absoluteOther = other.date.timeIntervalSinceReferenceDate
        return Stride(absoluteSelf.distance(to: absoluteOther))
    }

    public func advanced(by value: Stride) -> OperationQueue.OCombine.SchedulerTimeType {
        return OperationQueue.OCombine.SchedulerTimeType(date + value.magnitude)
    }
}

extension OperationQueue.OCombine.SchedulerTimeType.Stride {
    public typealias FloatLiteralType = TimeInterval

    public typealias IntegerLiteralType = TimeInterval

    public typealias Magnitude = TimeInterval

    public var timeInterval: TimeInterval {
        return magnitude
    }

    public static func < (lhs: OperationQueue.OCombine.SchedulerTimeType.Stride, rhs: OperationQueue.OCombine.SchedulerTimeType.Stride) -> Bool {
        return lhs.magnitude < rhs.magnitude
    }

    public static func * (lhs: OperationQueue.OCombine.SchedulerTimeType.Stride, rhs: OperationQueue.OCombine.SchedulerTimeType.Stride) -> OperationQueue.OCombine.SchedulerTimeType.Stride {
        return OperationQueue.OCombine.SchedulerTimeType.Stride(lhs.magnitude * rhs.magnitude)
    }

    public static func + (lhs: OperationQueue.OCombine.SchedulerTimeType.Stride, rhs: OperationQueue.OCombine.SchedulerTimeType.Stride) -> OperationQueue.OCombine.SchedulerTimeType.Stride {
        return OperationQueue.OCombine.SchedulerTimeType.Stride(lhs.magnitude + rhs.magnitude)
    }

    public static func - (lhs: OperationQueue.OCombine.SchedulerTimeType.Stride, rhs: OperationQueue.OCombine.SchedulerTimeType.Stride) -> OperationQueue.OCombine.SchedulerTimeType.Stride {
        return OperationQueue.OCombine.SchedulerTimeType.Stride(lhs.magnitude - rhs.magnitude)
    }

    public static func *= (lhs: inout OperationQueue.OCombine.SchedulerTimeType.Stride, rhs: OperationQueue.OCombine.SchedulerTimeType.Stride) {
        lhs.magnitude *= rhs.magnitude
    }

    public static func += (lhs: inout OperationQueue.OCombine.SchedulerTimeType.Stride, rhs: OperationQueue.OCombine.SchedulerTimeType.Stride) {
        lhs.magnitude += rhs.magnitude
    }

    public static func -= (lhs: inout OperationQueue.OCombine.SchedulerTimeType.Stride, rhs: OperationQueue.OCombine.SchedulerTimeType.Stride) {
        lhs.magnitude -= rhs.magnitude
    }

    public static func seconds(_ value: Int) -> OperationQueue.OCombine.SchedulerTimeType.Stride {
        return OperationQueue.OCombine.SchedulerTimeType.Stride(TimeInterval(value))
    }

    public static func seconds(_ value: Double) -> OperationQueue.OCombine.SchedulerTimeType.Stride {
        return OperationQueue.OCombine.SchedulerTimeType.Stride(TimeInterval(value))
    }

    public static func milliseconds(_ value: Int) -> OperationQueue.OCombine.SchedulerTimeType.Stride {
        return OperationQueue.OCombine.SchedulerTimeType.Stride(TimeInterval(value) / 1_000)
    }

    public static func microseconds(_ value: Int) -> OperationQueue.OCombine.SchedulerTimeType.Stride {
        return OperationQueue.OCombine.SchedulerTimeType.Stride(TimeInterval(value) / 1_000_000)
    }

    public static func nanoseconds(_ value: Int) -> OperationQueue.OCombine.SchedulerTimeType.Stride {
        return OperationQueue.OCombine.SchedulerTimeType.Stride(TimeInterval(value) / 1_000_000_000)
    }
}

extension OperationQueue.OCombine {
    // SAFETY: `stateLock` guards `action`, `queue`, `context` and `readyFromAfter`; `interval` is a `let`.
    @safe
    fileprivate final class DelayReadyOperation: Operation, Cancellable, @unchecked Sendable {
        private let stateLock = unsafe UnfairLock.allocate()
        private var action: (() -> Void)?
        private var readyFromAfter = false
        private var queue: OperationQueue?
        private let interval: SchedulerTimeType.Stride
        private var context: CancellationContext?

        init(
            action: @escaping () -> Void,
            queue: OperationQueue?,
            interval: SchedulerTimeType.Stride,
            context: CancellationContext?
        ) {
            self.action = action
            self.queue = queue
            self.interval = interval
            self.context = context
            super.init()
        }

        deinit {
            unsafe stateLock.deallocate()
        }

        override func main() {
            unsafe stateLock.lock()
            let pending = self.action.take()
            unsafe stateLock.unlock()
            guard let action = pending else { return }
            action()

            unsafe stateLock.lock()
            let nextQueue = self.queue.take()
            let nextContext = self.context.take()
            unsafe stateLock.unlock()
            guard let queue = nextQueue, let context = nextContext else { return }

            unsafe context.lock.lock()
            if context.operation == nil {
                unsafe context.lock.unlock()
                return
            }
            let nextOperation = DelayReadyOperation(
                action: action,
                queue: queue,
                interval: interval,
                context: context
            )
            context.operation = nextOperation
            queue.addOperation(nextOperation)
            unsafe context.lock.unlock()
            nextOperation.becomeReady(after: interval.timeInterval, from: .now())
        }

        override var isReady: Bool {
            guard super.isReady else { return false }
            unsafe stateLock.lock()
            defer { unsafe stateLock.unlock() }
            return readyFromAfter
        }
    }
}

extension OperationQueue.OCombine.DelayReadyOperation {
    private static let readySchedulingQueue =
        DispatchQueue(label: "DelayReadyOperation")

    fileprivate static func once(
        action: @escaping () -> Void,
        after: OperationQueue.OCombine.SchedulerTimeType
    ) -> OperationQueue.OCombine.DelayReadyOperation {
        let operation = OperationQueue.OCombine.DelayReadyOperation(
            action: action,
            queue: nil,
            interval: 0,
            context: nil
        )
        operation.becomeReady(
            after: after.date.timeIntervalSinceNow,
            from: .now()
        )
        return operation
    }

    fileprivate static func repeating(
        action: @escaping () -> Void,
        after: OperationQueue.OCombine.SchedulerTimeType,
        queue: OperationQueue,
        interval: OperationQueue.OCombine.SchedulerTimeType.Stride,
        context: CancellationContext
    ) -> OperationQueue.OCombine.DelayReadyOperation {
        let operation = OperationQueue.OCombine.DelayReadyOperation(
            action: action,
            queue: queue,
            interval: interval,
            context: context
        )
        operation.becomeReady(
            after: after.date.timeIntervalSinceNow,
            from: .now()
        )
        return operation
    }

    private func release() {
        unsafe stateLock.lock()
        let released = (action.take(), queue.take(), context.take())
        unsafe stateLock.unlock()
        withExtendedLifetime(released) {}
    }

    private func becomeReady(after: TimeInterval, from time: DispatchTime) {
        OperationQueue.OCombine.DelayReadyOperation.readySchedulingQueue
            .asyncAfter(deadline: time + after) { [weak self] in
                self?.becomeReady()
            }
    }

    private func becomeReady() {
        #if canImport(Darwin) || swift(<5.1)
            willChangeValue(forKey: "isReady")
        #else
            willChangeValue(for: \.isReady)
        #endif

        unsafe stateLock.lock()
        readyFromAfter = true
        unsafe stateLock.unlock()

        #if canImport(Darwin) || swift(<5.1)
            didChangeValue(forKey: "isReady")
        #else
            didChangeValue(for: \.isReady)
        #endif
    }
}

extension OperationQueue.OCombine.DelayReadyOperation {
    @safe
    fileprivate final class CancellationContext: Cancellable {
        let lock = unsafe UnfairLock.allocate()
        weak var operation: OperationQueue.OCombine.DelayReadyOperation?

        deinit {
            unsafe lock.deallocate()
        }
    }
}

extension OperationQueue.OCombine.DelayReadyOperation.CancellationContext {
    fileprivate func cancel() {
        unsafe lock.lock()
        let current = self.operation
        self.operation = nil
        unsafe lock.unlock()
        current?.release()
        current?.cancel()
    }
}

#if !canImport(Combine)
    extension OperationQueue: OpenCombine.Scheduler {

        public typealias SchedulerOptions = OCombine.SchedulerOptions

        public typealias SchedulerTimeType = OCombine.SchedulerTimeType

        public func schedule(options: SchedulerOptions?, _ action: @escaping () -> Void) {
            ocombine.schedule(options: options, action)
        }

        public func schedule(
            after date: SchedulerTimeType,
            tolerance: SchedulerTimeType.Stride,
            options: SchedulerOptions?,
            _ action: @escaping () -> Void
        ) {
            ocombine.schedule(after: date, tolerance: tolerance, options: options, action)
        }

        public func schedule(
            after date: SchedulerTimeType,
            interval: SchedulerTimeType.Stride,
            tolerance: SchedulerTimeType.Stride,
            options: SchedulerOptions?,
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

        public var now: SchedulerTimeType {
            return ocombine.now
        }

        public var minimumTolerance: SchedulerTimeType.Stride {
            return ocombine.minimumTolerance
        }
    }
#endif
