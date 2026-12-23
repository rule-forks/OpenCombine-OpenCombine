public import Foundation
public import OpenCombine

extension RunLoop {

    public struct OCombine: Scheduler {
        public let runLoop: RunLoop

        public init(_ runLoop: RunLoop) {
            self.runLoop = runLoop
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
                    self.magnitude = value
                }

                public init(floatLiteral value: TimeInterval) {
                    self.magnitude = value
                }

                public init(_ timeInterval: TimeInterval) {
                    self.magnitude = timeInterval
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

extension RunLoop.OCombine {
    public func schedule(options: SchedulerOptions?, _ action: @escaping () -> Void) {
        runLoop.performBlockPortably(action)
    }

    public func schedule(
        after date: SchedulerTimeType,
        tolerance: SchedulerTimeType.Stride,
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) {
        let timer = Timer(
            fire: date.date,
            interval: 0,
            repeats: false,
            block: { _ in action() }
        )
        timer.tolerance = tolerance.timeInterval
        runLoop.add(timer, forMode: .default)
    }

    public func schedule(
        after date: SchedulerTimeType,
        interval: SchedulerTimeType.Stride,
        tolerance: SchedulerTimeType.Stride,
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) -> any Cancellable {
        let timer = Timer(
            fire: date.date,
            interval: interval.timeInterval,
            repeats: true,
            block: { _ in action() }
        )
        timer.tolerance = tolerance.timeInterval
        runLoop.add(timer, forMode: .default)
        return AnyCancellable { timer.invalidate() }
    }

    public var now: SchedulerTimeType {
        return .init(Date())
    }

    public var minimumTolerance: SchedulerTimeType.Stride {
        return .init(0)
    }
}

extension RunLoop.OCombine.SchedulerTimeType {
    public func distance(to other: RunLoop.OCombine.SchedulerTimeType) -> Stride {
        let absoluteSelf = date.timeIntervalSinceReferenceDate
        let absoluteOther = other.date.timeIntervalSinceReferenceDate
        return Stride(absoluteSelf.distance(to: absoluteOther))
    }

    public func advanced(by value: Stride) -> RunLoop.OCombine.SchedulerTimeType {
        return RunLoop.OCombine.SchedulerTimeType(date + value.magnitude)
    }
}

extension RunLoop.OCombine.SchedulerTimeType.Stride {
    public typealias FloatLiteralType = TimeInterval

    public typealias IntegerLiteralType = TimeInterval

    public typealias Magnitude = TimeInterval

    public var timeInterval: TimeInterval { return magnitude }

    public static func < (lhs: RunLoop.OCombine.SchedulerTimeType.Stride, rhs: RunLoop.OCombine.SchedulerTimeType.Stride) -> Bool {
        return lhs.magnitude < rhs.magnitude
    }

    public static func * (lhs: RunLoop.OCombine.SchedulerTimeType.Stride, rhs: RunLoop.OCombine.SchedulerTimeType.Stride) -> RunLoop.OCombine.SchedulerTimeType.Stride {
        return RunLoop.OCombine.SchedulerTimeType.Stride(lhs.magnitude * rhs.magnitude)
    }

    public static func + (lhs: RunLoop.OCombine.SchedulerTimeType.Stride, rhs: RunLoop.OCombine.SchedulerTimeType.Stride) -> RunLoop.OCombine.SchedulerTimeType.Stride {
        return RunLoop.OCombine.SchedulerTimeType.Stride(lhs.magnitude + rhs.magnitude)
    }

    public static func - (lhs: RunLoop.OCombine.SchedulerTimeType.Stride, rhs: RunLoop.OCombine.SchedulerTimeType.Stride) -> RunLoop.OCombine.SchedulerTimeType.Stride {
        return RunLoop.OCombine.SchedulerTimeType.Stride(lhs.magnitude - rhs.magnitude)
    }

    public static func *= (lhs: inout RunLoop.OCombine.SchedulerTimeType.Stride, rhs: RunLoop.OCombine.SchedulerTimeType.Stride) {
        lhs.magnitude *= rhs.magnitude
    }

    public static func += (lhs: inout RunLoop.OCombine.SchedulerTimeType.Stride, rhs: RunLoop.OCombine.SchedulerTimeType.Stride) {
        lhs.magnitude += rhs.magnitude
    }

    public static func -= (lhs: inout RunLoop.OCombine.SchedulerTimeType.Stride, rhs: RunLoop.OCombine.SchedulerTimeType.Stride) {
        lhs.magnitude -= rhs.magnitude
    }

    public static func seconds(_ value: Int) -> RunLoop.OCombine.SchedulerTimeType.Stride {
        return RunLoop.OCombine.SchedulerTimeType.Stride(TimeInterval(value))
    }

    public static func seconds(_ value: Double) -> RunLoop.OCombine.SchedulerTimeType.Stride {
        return RunLoop.OCombine.SchedulerTimeType.Stride(TimeInterval(value))
    }

    public static func milliseconds(_ value: Int) -> RunLoop.OCombine.SchedulerTimeType.Stride {
        return RunLoop.OCombine.SchedulerTimeType.Stride(TimeInterval(value) / 1_000)
    }

    public static func microseconds(_ value: Int) -> RunLoop.OCombine.SchedulerTimeType.Stride {
        return RunLoop.OCombine.SchedulerTimeType.Stride(TimeInterval(value) / 1_000_000)
    }

    public static func nanoseconds(_ value: Int) -> RunLoop.OCombine.SchedulerTimeType.Stride {
        return RunLoop.OCombine.SchedulerTimeType.Stride(TimeInterval(value) / 1_000_000_000)
    }
}

#if !canImport(Combine)
    extension RunLoop: OpenCombine.Scheduler {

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
