extension ImmediateScheduler.SchedulerTimeType {
    public struct Stride: ExpressibleByFloatLiteral,
        Comparable,
        SignedNumeric,
        Codable,
        SchedulerTimeIntervalConvertible
    {
        public var magnitude: Int

        @inlinable
        public init(_ value: Int) {
            magnitude = value
        }

        @inlinable
        public init(integerLiteral value: Int) {
            self.init(value)
        }

        @inlinable
        public init(floatLiteral value: Double) {
            self.init(Int(value))
        }

        @inlinable
        public init?<BinaryIntegerType: BinaryInteger>(
            exactly source: BinaryIntegerType
        ) {
            guard let magnitude = Int(exactly: source) else {
                return nil
            }
            self.init(magnitude)
        }
    }
}

extension ImmediateScheduler.SchedulerTimeType.Stride {
    public typealias FloatLiteralType = Double

    public typealias IntegerLiteralType = Int

    public typealias Magnitude = Int

    @inlinable
    public static func < (lhs: ImmediateScheduler.SchedulerTimeType.Stride, rhs: ImmediateScheduler.SchedulerTimeType.Stride) -> Bool {
        return lhs.magnitude < rhs.magnitude
    }

    @inlinable
    public static func * (lhs: ImmediateScheduler.SchedulerTimeType.Stride, rhs: ImmediateScheduler.SchedulerTimeType.Stride) -> ImmediateScheduler.SchedulerTimeType.Stride {
        return ImmediateScheduler.SchedulerTimeType.Stride(lhs.magnitude * rhs.magnitude)
    }

    @inlinable
    public static func + (lhs: ImmediateScheduler.SchedulerTimeType.Stride, rhs: ImmediateScheduler.SchedulerTimeType.Stride) -> ImmediateScheduler.SchedulerTimeType.Stride {
        return ImmediateScheduler.SchedulerTimeType.Stride(lhs.magnitude + rhs.magnitude)
    }

    @inlinable
    public static func - (lhs: ImmediateScheduler.SchedulerTimeType.Stride, rhs: ImmediateScheduler.SchedulerTimeType.Stride) -> ImmediateScheduler.SchedulerTimeType.Stride {
        return ImmediateScheduler.SchedulerTimeType.Stride(lhs.magnitude - rhs.magnitude)
    }

    @inlinable
    public static func -= (lhs: inout ImmediateScheduler.SchedulerTimeType.Stride, rhs: ImmediateScheduler.SchedulerTimeType.Stride) {
        lhs.magnitude -= rhs.magnitude
    }

    public static func *= (lhs: inout ImmediateScheduler.SchedulerTimeType.Stride, rhs: ImmediateScheduler.SchedulerTimeType.Stride) {
        lhs.magnitude *= rhs.magnitude
    }

    public static func += (lhs: inout ImmediateScheduler.SchedulerTimeType.Stride, rhs: ImmediateScheduler.SchedulerTimeType.Stride) {
        lhs.magnitude += rhs.magnitude
    }

    public static func seconds(_: Int) -> ImmediateScheduler.SchedulerTimeType.Stride { return 0 }

    public static func seconds(_: Double) -> ImmediateScheduler.SchedulerTimeType.Stride { return 0 }

    public static func milliseconds(_: Int) -> ImmediateScheduler.SchedulerTimeType.Stride { return 0 }

    public static func microseconds(_: Int) -> ImmediateScheduler.SchedulerTimeType.Stride { return 0 }

    public static func nanoseconds(_: Int) -> ImmediateScheduler.SchedulerTimeType.Stride { return 0 }
}
