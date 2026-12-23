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

            public func distance(to other: SchedulerTimeType) -> Stride {
                let absoluteSelf = date.timeIntervalSinceReferenceDate
                let absoluteOther = other.date.timeIntervalSinceReferenceDate
                return Stride(absoluteSelf.distance(to: absoluteOther))
            }

            public func advanced(by value: Stride) -> SchedulerTimeType {
                return SchedulerTimeType(date + value.magnitude)
            }

            public struct Stride: SchedulerTimeIntervalConvertible,
                Comparable,
                SignedNumeric,
                ExpressibleByFloatLiteral,
                Codable
            {

                public typealias FloatLiteralType = TimeInterval

                public typealias IntegerLiteralType = TimeInterval

                public typealias Magnitude = TimeInterval

                public var magnitude: TimeInterval

                public var timeInterval: TimeInterval {
                    return magnitude
                }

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

                public static func < (lhs: Stride, rhs: Stride) -> Bool {
                    return lhs.magnitude < rhs.magnitude
                }

                public static func * (lhs: Stride, rhs: Stride) -> Stride {
                    return Stride(lhs.magnitude * rhs.magnitude)
                }

                public static func + (lhs: Stride, rhs: Stride) -> Stride {
                    return Stride(lhs.magnitude + rhs.magnitude)
                }

                public static func - (lhs: Stride, rhs: Stride) -> Stride {
                    return Stride(lhs.magnitude - rhs.magnitude)
                }

                public static func *= (lhs: inout Stride, rhs: Stride) {
                    lhs.magnitude *= rhs.magnitude
                }

                public static func += (lhs: inout Stride, rhs: Stride) {
                    lhs.magnitude += rhs.magnitude
                }

                public static func -= (lhs: inout Stride, rhs: Stride) {
                    lhs.magnitude -= rhs.magnitude
                }

                public static func seconds(_ value: Int) -> Stride {
                    return Stride(TimeInterval(value))
                }

                public static func seconds(_ value: Double) -> Stride {
                    return Stride(TimeInterval(value))
                }

                public static func milliseconds(_ value: Int) -> Stride {
                    return Stride(TimeInterval(value) / 1_000)
                }

                public static func microseconds(_ value: Int) -> Stride {
                    return Stride(TimeInterval(value) / 1_000_000)
                }

                public static func nanoseconds(_ value: Int) -> Stride {
                    return Stride(TimeInterval(value) / 1_000_000_000)
                }
            }
        }

        public struct SchedulerOptions {
        }

        @safe
        private final class DelayReadyOperation: Operation, Cancellable, @unchecked Sendable {

            @safe
            fileprivate final class CancellationContext: Cancellable {
                let lock = unsafe UnfairLock.allocate()
                weak var operation: DelayReadyOperation?

                deinit {
                    unsafe lock.deallocate()
                }

                func cancel() {
                    unsafe lock.lock()
                    guard let operation = self.operation else {
                        unsafe lock.unlock()
                        return
                    }
                    unsafe lock.unlock()
                    operation.action = nil
                    operation.queue = nil
                    operation.context = nil
                    operation.cancel()
                }
            }

            private static let readySchedulingQueue =
                DispatchQueue(label: "DelayReadyOperation")

            private let readyFromAfterLock = unsafe UnfairLock.allocate()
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
                unsafe readyFromAfterLock.deallocate()
            }

            static func once(
                action: @escaping () -> Void,
                after: SchedulerTimeType
            ) -> DelayReadyOperation {
                let operation = DelayReadyOperation(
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

            static func repeating(
                action: @escaping () -> Void,
                after: SchedulerTimeType,
                queue: OperationQueue,
                interval: SchedulerTimeType.Stride,
                context: CancellationContext
            ) -> DelayReadyOperation {
                let operation = DelayReadyOperation(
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

            override func main() {
                guard let action = self.action.take() else { return }
                action()

                guard let queue = self.queue.take(),
                    let context = self.context.take()
                else {
                    self.queue = nil
                    self.context = nil
                    return
                }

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

            private func becomeReady(after: TimeInterval, from time: DispatchTime) {
                DelayReadyOperation.readySchedulingQueue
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

                unsafe readyFromAfterLock.lock()
                readyFromAfter = true
                unsafe readyFromAfterLock.unlock()

                #if canImport(Darwin) || swift(<5.1)
                    didChangeValue(forKey: "isReady")
                #else
                    didChangeValue(for: \.isReady)
                #endif
            }

            override var isReady: Bool {
                guard super.isReady else { return false }
                unsafe readyFromAfterLock.lock()
                defer { unsafe readyFromAfterLock.unlock() }
                return readyFromAfter
            }
        }

        public func schedule(
            options: SchedulerOptions?,
            _ action: @escaping () -> Void
        ) {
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

    public var ocombine: OCombine {
        return OCombine(self)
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
