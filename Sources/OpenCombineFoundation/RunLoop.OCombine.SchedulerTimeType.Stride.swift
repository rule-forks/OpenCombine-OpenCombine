public import Foundation
public import OpenCombine

extension RunLoop.OCombine.SchedulerTimeType {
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
