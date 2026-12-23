public import Foundation
public import OpenCombine

#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

extension OperationQueue.OCombine.SchedulerTimeType {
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
